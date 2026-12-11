pragma Singleton
import QtQml
import Quickshell
import qs.services
import "PolicyChain.qml"
import "DecisionDecider.qml"

Singleton {
    readonly property var prof: Profiler.scope("launcher.takeover", { category: "launcher" })
    readonly property var tracer: Logger.scope("launcher.takeover", { category: "launcher" })
    function _evaluateTakeoverRequests(parentEv, childEvs, ctx) {
        tracer.trace("evaluateTakeoverRequests", function() { return { parentId: parentEv && parentEv.node && parentEv.node.id, childCount: (childEvs || []).length }; });
        var claims = [];
        if (!childEvs || !childEvs.length) return claims;

        for (var ci = 0; ci < childEvs.length; ci += 1) {
            var child = childEvs[ci];
            if (child.allowed === false || (!child.visible && !child.candidate)) continue;
            var childClaims = emitClaims(child, parentEv, ctx);
            claims = claims.concat(childClaims);
        }

        claims.sort(function(a, b) {
            return b.strength - a.strength || String(a.claimantId).localeCompare(String(b.claimantId))
                || String(a.kind).localeCompare(String(b.kind));
        });
        return claims;
    }

    readonly property var evaluateTakeoverRequests: prof.fn("evaluateTakeoverRequests", _evaluateTakeoverRequests)

    function emitClaims(childEv, parentEv, ctx) {
        var claims = [];
        var child = childEv.node;
        var parent = parentEv.node;
        if (!child || !parent) return claims;

        var profile = (parentEv.node.evaluationProfile && parentEv.node.evaluationProfile.profile) || {};
        var takeoverRequestRaw = profile.takeoverRequest;
        var takeoverNames = takeoverRequestRaw === undefined
            ? ["child-own-match-parent-no-own-match", "explicit-child-token", "child-covers-passed-tokens", "own-score-dominates-takeover"]
            : takeoverRequestRaw;

        PolicyChain.run(takeoverNames, function(name, spec) {
            var policy = PolicyChain.resolvePolicy(ctx, "takeoverRequest", spec);
            if (!policy) return null;
            var result = policy.apply(childEv, parentEv, ctx, spec && spec.args);
            if (result && Array.isArray(result)) {
                claims = claims.concat(result);
                return result.length > 0 ? true : null;
            }
            if (result && result.claimantId) {
                claims.push(result);
                return result;
            }
            return null;
        }, "accumulate");

        return claims;
    }

    function _decideTakeover(parentEv, claims, ctx) {
        tracer.trace("decideTakeover", function() { return { parentId: parentEv && parentEv.node && parentEv.node.id, claimCount: (claims || []).length }; });
        if (!claims || !claims.length) {
            return {
                accepted: false,
                ownerId: parentEv.node ? parentEv.node.id : "",
                representation: "keep-parent",
                retainParent: true,
                suppressParentActions: false,
                selectedOwnerId: parentEv.node ? parentEv.node.id : "",
                defaultActionOwnerId: parentEv.node ? parentEv.node.id : "",
                activation: "normal",
                reason: "no takeover claims"
            };
        }

        var profile = (parentEv.node.evaluationProfile && parentEv.node.evaluationProfile.profile) || {};
        var takeoverAcceptRaw = profile.takeoverAccept;
        var acceptNames = takeoverAcceptRaw === undefined ? ["accept-dominated-claims"] : takeoverAcceptRaw;
        var acceptVotes = [];
        PolicyChain.run(acceptNames, function(name, spec) {
            var policy = PolicyChain.resolvePolicy(ctx, "takeoverAccept", spec);
            if (!policy) return null;
            var vote = policy.apply(parentEv, claims, ctx, spec && spec.args);
            if (vote && vote.decision) acceptVotes.push(vote);
            return vote;
        }, "accumulate");

        var acceptReduced = DecisionDecider.reduce("takeoverAccept", acceptVotes, { mode: "first-wins", tieBreak: "first" });
        var accepted = acceptReduced && acceptReduced.decision;
        if (!accepted || !accepted.accepted) {
            return {
                accepted: false,
                ownerId: parentEv.node ? parentEv.node.id : "",
                representation: "keep-parent",
                retainParent: true,
                suppressParentActions: false,
                selectedOwnerId: parentEv.node ? parentEv.node.id : "",
                defaultActionOwnerId: parentEv.node ? parentEv.node.id : "",
                activation: "normal",
                reason: accepted ? accepted.reason : "no accept policy matched"
            };
        }

        return accepted;
    }

    readonly property var decideTakeover: prof.fn("decideTakeover", _decideTakeover)

    function defaultAcceptPolicy(parentEv, claims, ctx, args) {
        tracer.trace("defaultAcceptPolicy", function() { return { parentId: parentEv && parentEv.node && parentEv.node.id, claimCount: (claims || []).length }; });
        if (!claims || !claims.length) {
            return { decision: { accepted: false, reason: "no claims" }, reasons: [{ code: "no_claims", text: "no claims" }] };
        }

        var parentOwn = Number(parentEv.ownScoreBase === undefined ? parentEv.ownScore || 0 : parentEv.ownScoreBase);
        var margin = Number(args && args.scoreMargin !== undefined ? args.scoreMargin : 0.15);
        var tieMargin = Number(args && args.tieMargin !== undefined ? args.tieMargin : 0.06);
        var byChild = Object.create(null);
        // Multiple policies can vote for one child. They are corroboration,
        // not multiple competing subjects. Only a genuinely dominant claim
        // participates in takeover.
        for (var i = 0; i < claims.length; i++) {
            var claim = claims[i];
            var child = findChildEv(parentEv, claim.claimantId);
            if (!child || child.allowed === false || claim.targetId !== parentEv.node.id)
                continue;
            var own = Number(child.ownScoreBase === undefined ? child.ownScore || 0 : child.ownScoreBase);
            var dominant = claim.kind === "defaultAction" || claim.kind === "structuralChildOwnMatch"
                || (claim.kind === "selection" && own > parentOwn + margin);
            if (!dominant) continue;
            var previous = byChild[claim.claimantId];
            if (!previous || claim.strength > previous.claim.strength)
                byChild[claim.claimantId] = { claim: claim, own: own };
        }
        var contenders = Object.keys(byChild).map(function(id) { return byChild[id]; });
        contenders.sort(function(a, b) {
            return b.claim.strength - a.claim.strength || b.own - a.own
                || String(a.claim.claimantId).localeCompare(String(b.claim.claimantId));
        });
        if (!contenders.length)
            return { decision: { accepted: false, reason: "no dominant child claim" },
                reasons: [{ code: "no_dominant_claim", text: "No child can overtake its parent" }] };

        var best = contenders[0];
        var competing = contenders.filter(function(candidate) {
            return best.claim.strength - candidate.claim.strength <= 0.05
                && Math.abs(best.own - candidate.own) <= tieMargin;
        });
        var ambiguous = competing.length > 1;
        var retain = ambiguous || (!!(args && args.retainParentWhenParentMatched)
            && (parentEv.ownVisible || parentOwn > 0));
        var owner = ambiguous ? "" : best.claim.claimantId;
        var reason = ambiguous ? "several independently supported children; retain context"
            : "dominant child: " + best.claim.reason;
        return {
            decision: {
                accepted: true,
                ambiguous: ambiguous,
                childIds: competing.map(function(c) { return c.claim.claimantId; }),
                ownerId: owner,
                representation: retain ? "nested-group" : "promote-child",
                retainParent: retain,
                suppressParentActions: true,
                selectedOwnerId: owner,
                defaultActionOwnerId: owner,
                activation: parentEv.node.risk || parentEv.node.dangerous ? "confirm" : "normal",
                includeAllChildren: false,
                reason: reason
            },
            reasons: [{ code: ambiguous ? "ambiguous_claims" : "dominant_claim", text: reason }]
        };
    }

    // Map local evidence positions back to token objects retained by TokenFlow.
    // Repeated fields and repeated tokens must not inflate coverage.
    function coveredTokens(ev, fallback) {
        var tokens = ev.queryTokens || fallback || [];
        var result = [];
        var evidence = ev.ownEvidence || ev.evidence || [];
        for (var i = 0; i < evidence.length; i++) {
            var item = evidence[i];
            if (item.field === "usage" || item.field === "recency") continue;
            var indexes = item.tokenIndex !== undefined ? [item.tokenIndex] : item.tokenIndexes || [];
            for (var j = 0; j < indexes.length; j++) {
                var token = tokens[indexes[j]];
                if (token && result.indexOf(token) < 0) result.push(token);
            }
        }
        return result;
    }

    function findChildEv(parentEv, childId) {
        if (!parentEv || !parentEv.children) return null;
        for (var i = 0; i < parentEv.children.length; i += 1) {
            if (parentEv.children[i].node && parentEv.children[i].node.id === childId)
                return parentEv.children[i];
        }
        return null;
    }

    function childOwnMatchParentNoOwnMatch(childEv, parentEv, ctx, args) {
        tracer.trace("childOwnMatchParentNoOwnMatch", function() { return { childId: childEv && childEv.node && childEv.node.id, parentId: parentEv && parentEv.node && parentEv.node.id }; });
        var claims = [];
        if (!childEv || !parentEv || !childEv.node || !parentEv.node) return claims;
        var minChildScore = (args && args.minChildScore) || 0.05;
        var maxParentScore = (args && args.maxParentScore) || 0;
        var childOwn = !!(childEv.ownVisible || (childEv.ownScore || 0) > minChildScore);
        var parentOwn = !!(parentEv.ownVisible || (parentEv.ownScore || 0) > maxParentScore);
        if (childOwn && !parentOwn) {
            claims.push({
                claimantId: childEv.node.id,
                targetId: parentEv.node.id,
                kind: "structuralChildOwnMatch",
                strength: 0.95,
                reason: "child-own-match-parent-no-own-match: parent is context only",
                evidence: [{ field: "structural-child-own-match", value: childEv.ownScore || childEv.score || 0 }]
            });
        }
        return claims;
    }

    function explicitChildToken(childEv, parentEv, ctx, args) {
        tracer.trace("explicitChildToken", function() { return { childId: childEv && childEv.node && childEv.node.id }; });
        var claims = [];
        if (!childEv.visible || !childEv.ownScore) return claims;
        var tokens = parentEv.queryTokens || ctx.query && ctx.query.tokens || [];
        if (tokens.length === 0) return claims;
        var parentCovered = coveredTokens(parentEv, tokens);
        var childCovered = coveredTokens(childEv, parentEv.tokenFlow && parentEv.tokenFlow.passed || tokens);
        var uniqueTokens = childCovered.filter(function(token) {
            return tokens.indexOf(token) >= 0 && parentCovered.indexOf(token) < 0;
        }).length;

        if (uniqueTokens > 0) {
            claims.push({
                claimantId: childEv.node.id,
                targetId: parentEv.node.id,
                kind: "selection",
                strength: 0.6 + (uniqueTokens / tokens.length) * 0.3,
                reason: "explicit-child-token: child covers " + uniqueTokens + " unique tokens",
                evidence: [{ field: "token-coverage", value: uniqueTokens / tokens.length }]
            });
        }

        return claims;
    }

    function childCoversPassedTokens(childEv, parentEv, ctx, args) {
        tracer.trace("childCoversPassedTokens", function() { return { childId: childEv && childEv.node && childEv.node.id }; });
        var claims = [];
        var tokenFlow = parentEv.tokenFlow;
        if (!tokenFlow || !tokenFlow.passed || tokenFlow.passed.length === 0) return claims;

        var covered = coveredTokens(childEv, tokenFlow.passed);
        var coveredCount = tokenFlow.passed.filter(function(token) { return covered.indexOf(token) >= 0; }).length;
        if (coveredCount === tokenFlow.passed.length && childEv.ownScore > 0) {
            claims.push({
                claimantId: childEv.node.id,
                targetId: parentEv.node.id,
                kind: "defaultAction",
                strength: 0.5 + (coveredCount / tokenFlow.passed.length) * 0.3,
                reason: "child-covers-passed-tokens: covers " + coveredCount + " of " + tokenFlow.passed.length + " passed tokens",
                evidence: [{ field: "passed-token-coverage", value: coveredCount / tokenFlow.passed.length }]
            });
        }

        return claims;
    }

    function ownScoreDominatesTakeover(childEv, parentEv, ctx, args) {
        tracer.trace("ownScoreDominatesTakeover", function() { return { childId: childEv && childEv.node && childEv.node.id }; });
        var claims = [];
        var margin = (args && args.margin) || 0.18;
        if (!childEv.ownScore || !parentEv.ownScore) return claims;
        if (childEv.ownScore >= parentEv.ownScore + margin) {
            claims.push({
                claimantId: childEv.node.id,
                targetId: parentEv.node.id,
                kind: "selection",
                strength: 0.7,
                reason: "own-score-dominates: child score " + childEv.ownScore.toFixed(3) + " beats parent " + parentEv.ownScore.toFixed(3) + " by " + margin,
                evidence: [{ field: "score-margin", value: childEv.ownScore - parentEv.ownScore }]
            });
        }
        return claims;
    }

    function exactActionTokenTakeover(childEv, parentEv, ctx, args) {
        tracer.trace("exactActionTokenTakeover", function() { return { childId: childEv && childEv.node && childEv.node.id }; });
        var claims = [];
        if (!childEv.node || !childEv.node.switchActions) return claims;
        var tokens = ctx.query && ctx.query.tokens || [];
        if (tokens.length === 0) return claims;

        var lastToken = tokens[tokens.length - 1];
        var actionLabels = ["on", "off", "toggle", "enable", "disable", "connect", "disconnect"];
        if (actionLabels.indexOf(lastToken.normalized) < 0) return claims;

        claims.push({
            claimantId: childEv.node.id,
            targetId: parentEv.node.id,
            kind: "defaultAction",
            strength: 0.85,
            reason: "exact-action-token: last token '" + lastToken.raw + "' matches switch action alias",
            evidence: [{ field: "action-token-match", value: 1.0 }]
        });

        return claims;
    }
}
