import QtQml
import QtCore
import Quickshell
import Quickshell.Io
import qs.services
import "../logic/"
import "../logic/EvaluationProfiles.js" as EvalProfiles

StreamingBackendBase {
    id: root
    readonly property var tracer: Logger.scope("backend.files", {category:"backend"})
    property FileQueryParser fileQueryParser: FileQueryParser {}
    property string searchRoot: TestMode.isActive && Quickshell.env("PHENIX_SHELL_FILE_ROOT")
        ? Quickshell.env("PHENIX_SHELL_FILE_ROOT")
        : StandardPaths.writableLocation(StandardPaths.HomeLocation).toString().replace("file://", "")
    property var currentRequest: null
    property int nextRequestId: 0

    category: qsTr("Files")
    backendId: "files"
    name: qsTr("Files")
    helpDescription: qsTr("Browse directories and search filenames")
    helpIcon: "folder"
    helpPrefixes: ["@file", "@files"]
    priority: 60
    maxResults: 128
    routes: [
        { prefix: "@file", priority: 60, combine: "exclusive", afterEmpty: "stop" },
        { prefix: "@files", priority: 60, combine: "exclusive", afterEmpty: "stop" },
        { pattern: "^~(?:$|[ /].*)", priority: 60, combine: "exclusive", afterEmpty: "stop" },
        { pattern: "^/(.*)", priority: 60, combine: "exclusive", afterEmpty: "stop" },
        { pattern: "^file://(.*)", priority: 60, combine: "exclusive", afterEmpty: "stop" }
    ]

    function planFor(raw) {
        var ctx = controller ? controller.searchOptions() : {};
        return fileQueryParser.discoveryPlan(raw, searchRoot, ctx);
    }

    function shouldParticipate(rawQuery, directive, query) {
        return !!planFor(rawQuery);
    }

    function cancelSearch(query, generation) {
        var request = currentRequest;
        currentRequest = null;
        if (request) {
            request.callback = null;
            request.running = false;
        }
        activeQuery = "";
        activeGeneration = 0;
    }

    function resultsAsync(query, callback) {
        cancelSearch(activeQuery, activeGeneration);
        var plan = planFor(query);
        if (!plan) { callback({op:"complete",done:true,status:"complete"}); return; }
        if (TestMode.isActive && Quickshell.env("PHENIX_SHELL_FILE_TEST_DELAY_MS"))
            plan.testDelay = Number(Quickshell.env("PHENIX_SHELL_FILE_TEST_DELAY_MS")) / 1000;
        var worker = decodeURIComponent(Qt.resolvedUrl("../worker/file_discovery.py").toString().replace(/^file:\/\//, ""));
        var request = workerComponent.createObject(root, {
            requestId: ++nextRequestId, callback: callback, queryText: query
        });
        if (!request) { callback({op:"complete",done:true,status:"failed",progress:{message:"Cannot start discovery"}}); return; }
        currentRequest = request;
        beginSearch(query, controller ? controller.generation : 0);
        request.exec({command:["python3", "-u", worker, JSON.stringify(plan)]});
    }

    function receiveEvent(request, event) {
        if (currentRequest !== request || !request.callback || request.finished) return;
        var callback = request.callback;
        if (event.done) {
            request.finished = true;
            request.callback = null;
            currentRequest = null;
            finishSearch(request.queryText, activeGeneration);
        }
        callback(event);
    }

    property Component workerComponent: Component {
        Process {
            id: request
            property int requestId: 0
            property var callback: null
            property string queryText: ""
            property bool finished: false
            stdout: SplitParser {
                onRead: function(data) {
                    try {
                        var event = JSON.parse(data);
                        root.receiveEvent(request, event);
                    } catch (error) {
                        root.receiveEvent(request, {op:"complete",done:true,status:"failed",
                            progress:{message:"Invalid discovery event: " + error}});
                        request.running = false;
                    }
                }
            }
            onExited: function(exitCode, exitStatus) {
                Qt.callLater(function() {
                    if (!request.finished && root.currentRequest === request)
                        root.receiveEvent(request, {op:"complete",done:true,status:"failed",
                            progress:{message:"Discovery exited without completion (" + exitCode + ")"}});
                    request.destroy();
                });
            }
        }
    }

    function rootNode(query, context) {
        var raw = context && context.directive ? context.directive.raw : query && query.raw || "";
        if (!planFor(raw)) return null;
        var children = root.compositeQuery === raw ? compositeResults.map(nodeForResult) : [];
        return backendRootDto(children, {
            behavior: {providerDiscovery:true},
            subtitle: qsTr("Filesystem discovery")
        });
    }

    function nodeForResult(item) {
        var meta = Object.assign({}, item.metadata || {});
        var path = meta.path || "";
        var directory = meta.isDirectory === true;
        if (directory) meta.replaceQuery = displayPath(path).replace(/\/$/, "") + "/";
        var action = directory
            ? actionDto("browse", qsTr("Browse"), {path:path,actionId:"browse",replaceQuery:meta.replaceQuery})
            : actionDto("open", qsTr("Open"), {path:path,actionId:"open"});
        action.default = true;
        var actions = [action];
        if (directory) actions.push(actionDto("open", qsTr("Open"), {path:path,actionId:"open"}));
        else actions.push(actionDto("open-folder",qsTr("Open Folder"),{path:path,actionId:"open-folder"}));
        actions.push(actionDto("copy-path",qsTr("Copy Path"),{path:path,actionId:"copy-path"}));
        var parentPath = path.slice(0,path.lastIndexOf("/")) || "/";
        return nodeDto({
            id: item.id, kind: directory ? "directory-result" : "file-result",
            label: item.title, subtitle: displayPath(path), icon: directory ? "folder" : iconForPath(path),
            path: path, showWhenQueryEmpty: true,
            evaluationProfile: EvalProfiles.leafProfile({strategies:[],evidence:["provider-discovery"]}),
            behavior:{displayPolicy:{contextLabel:displayPath(parentPath)}},
            actionList:actions,
            meta:meta
        });
    }

    function displayPath(path) {
        if (path === searchRoot) return "~";
        return path.indexOf(searchRoot + "/") === 0 ? "~" + path.slice(searchRoot.length) : path;
    }

    function iconForPath(path) {
        if (/\.(png|jpe?g|webp|svg|gif)$/i.test(path)) return "image-x-generic";
        if (/\.(mp4|mkv|webm|mov)$/i.test(path)) return "video-x-generic";
        if (/\.(mp3|flac|ogg|wav)$/i.test(path)) return "audio-x-generic";
        if (/\.pdf$/i.test(path)) return "application-pdf";
        return "text-x-generic";
    }

    function activate(result, action) {
        tracer.info("activate", function() { return { path: result?.metadata?.path || action?.payload?.path, actionId: action?.id }; });
        if (action && action.id === "browse" && controller && action.payload && action.payload.replaceQuery) {
            controller.queryReplacementRequested(action.payload.replaceQuery);
            return;
        }
        if (TestMode.isActive) {
            print("FILES BACKEND: test mode, skipping file activation");
            return;
        }
        const payload = action && action.payload ? action.payload : null;
        const metadata = result ? result.metadata || {} : {};
        if (!result || !(metadata.path || payload && payload.path))
            return;

        const path = metadata.path || payload.path;
        if (!action || action.id === "open") {
            Quickshell.execDetached({ command: ["xdg-open", path] });
        } else if (action.id === "open-folder") {
            const folder = path.slice(0, path.lastIndexOf("/")) || "/";
            Quickshell.execDetached({ command: ["xdg-open", folder] });
        } else if (action.id === "copy-path") {
            Quickshell.execDetached({ command: ["wl-copy", path] });
        }
    }
}
