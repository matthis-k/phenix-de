//@ pragma UseQApplication
//@ pragma ShellId phenix-component-workbench
import QtQuick
import Quickshell
import Quickshell.Io
import "components/workbench" as Workbench

ShellRoot {
    property Workbench.Workbench workbench: Workbench.Workbench {}
    IpcHandler {
        target:"visualReplay"
        function interact(payload:string):string {
            var request = JSON.parse(payload);
            var result = {ok:true};
            if (request.action === "select")
                result = workbench.selectStory(request.story,request.properties || {});
            else if (request.action === "edit")
                result = workbench.editProperty(request.property,request.value);
            else if (request.action !== "state" && request.action !== "open")
                result = {ok:false,error:"Unknown workbench action"};
            return JSON.stringify(Object.assign({},result,{after:workbench.snapshot()}));
        }
        function catalog():string { return JSON.stringify(workbench.stories); }
    }
}
