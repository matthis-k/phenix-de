.pragma library

// Each scenario is data: native inputs plus observable assertions. The runner
// has no component-specific code. Custom fixture wrappers may expose named
// targets and workbenchObservations.
function scenarios(id) {
    var data = {
        "small-button":[
            {id:"pointer-keyboard",steps:[{op:"click"},{op:"expect",path:"events.clicked",equals:1},
                {op:"key",key:"space"},{op:"expect",path:"events.clicked",equals:2}]},
            {id:"disabled",properties:{enabled:false},steps:[{op:"click"},{op:"expect",path:"events.clicked",equals:0}]},
            {id:"long-label",properties:{width:112,text:"Long action label"},steps:[
                {op:"expect",path:"properties.labelTruncated",equals:true},{op:"capture",name:"elided"}]}
        ],
        "icon-button":[{id:"tooltip",properties:{toolTipText:"Search"},steps:[
            {op:"hover",path:"properties._toolTipShown",capture:"visible"},
            {op:"expect",path:"properties._toolTipShown",equals:false}]}],
        "icon":[{id:"aspect-ratio",properties:{width:80,height:28,implicitSize:16},steps:[
            {op:"expect",path:"properties.renderedSize",equals:16},
            {op:"edit",property:"width",value:24},
            {op:"expect",path:"properties.renderedSize",equals:16},
            {op:"edit",property:"height",value:12},
            {op:"expect",path:"properties.renderedSize",equals:12}]}],
        "confirm-button":[
            {id:"cancel-confirm",properties:{confirmTimeoutMs:1600},steps:[
                {op:"click"},{op:"expect",path:"properties.confirming",equals:true},
                {op:"expect",path:"events.confirmed",equals:0},{op:"capture",name:"armed"},
                {op:"key",key:"Escape"},{op:"expect",path:"properties.confirming",equals:false},
                {op:"expect",path:"events.cancelled",equals:1},{op:"click"},{op:"click"},
                {op:"expect",path:"events.confirmed",equals:1},{op:"expect",path:"properties.confirming",equals:false}]},
            {id:"timeout",properties:{confirmTimeoutMs:700},steps:[
                {op:"click"},{op:"expect",path:"properties.confirming",equals:true},
                {op:"expect",path:"properties.confirming",equals:false},{op:"expect",path:"events.confirmed",equals:0}]}
        ],
        "switch":[
            {id:"toggle",steps:[{op:"click"},{op:"expect",path:"properties.switchProgress",minimum:0.99},
                {op:"expect",path:"properties.checked",equals:true},{op:"expect",path:"events.toggled",equals:1},{op:"capture",name:"on"}]},
            {id:"disabled",properties:{enabled:false},steps:[{op:"click"},{op:"expect",path:"properties.checked",equals:false}]}
        ],
        "slider":[
            {id:"drag-keyboard",steps:[{op:"drag",from:0.5,to:0.85},
                {op:"expect",path:"properties.value",minimum:70,maximum:100},
                {op:"remember",name:"value",path:"properties.value"},{op:"key",key:"Left"},
                {op:"expect",path:"properties.value",fromRemembered:"value",delta:-5},{op:"capture",name:"dragged"}]},
            {id:"disabled",properties:{enabled:false},steps:[{op:"drag",from:0.5,to:0.85},{op:"expect",path:"properties.value",equals:50}]}
        ],
        "legend":[{id:"series-toggle",steps:[{op:"remember",name:"checked",path:"properties.effectiveChecked"},
            {op:"click"},{op:"expect",path:"properties.effectiveChecked",differentFrom:"checked"},{op:"capture",name:"hidden"}]}],
        "radial":[{id:"live-edit",steps:[{op:"remember",name:"revision",path:"revision"},
            {op:"edit",property:"percent",value:73},{op:"expect",path:"properties.valueText",equals:"73%"},
            {op:"expect",path:"revision",fromRemembered:"revision"},{op:"capture",name:"updated"}]}]
    };
    return data[id] || [];
}
