// Coordinates are logical pixels, including monitor offsets. Keep client IDs stable.
function box(client) {
    return { x: client.at[0], y: client.at[1], w: client.size[0], h: client.size[1] }
}
function contains(b, x, y) {
    return x >= b.x && x < b.x+b.w && y >= b.y && y < b.y+b.h
}
function zone(b, x, y, previous) {
    const edges = [["left",x-b.x,b.w],["right",b.x+b.w-x,b.w],
                   ["top",y-b.y,b.h],["bottom",b.y+b.h-y,b.h]]
    const last = edges.find(e => e[0] === previous)
    if (last && last[1] <= last[2]/4+8) return previous
    edges.sort((a,b) => a[1]/a[2]-b[1]/b[2])
    return edges[0][1] < edges[0][2]/4-(previous === "swap" ? 8 : 0) ? edges[0][0] : "swap"
}
function bounds(items) {
    const x = Math.min(...items.map(b=>b.x)), y = Math.min(...items.map(b=>b.y))
    return {x:x,y:y,w:Math.max(...items.map(b=>b.x+b.w))-x,h:Math.max(...items.map(b=>b.y+b.h))-y}
}
// Dwindle doesn't expose its tree. Only infer a split if exactly one seam
// crosses the entire parent. Aligned grids can have several valid trees.
function tree(items) {
    if (items.length === 1) return items[0]
    const cuts = []
    for (const axis of ["x","y"]) {
        const length = axis === "x" ? "w" : "h"
        const sorted = items.slice().sort((a,b)=>a[axis]-b[axis])
        let end = -Infinity
        for (let i=1;i<sorted.length;i++) {
            end = Math.max(end,sorted[i-1][axis]+sorted[i-1][length])
            if (end <= sorted[i][axis]) cuts.push({axis:axis,i:i,sorted:sorted,gap:sorted[i][axis]-end})
        }
    }
    if (cuts.length !== 1) return null
    const cut = cuts[0], length = cut.axis === "x" ? "w" : "h"
    const a = cut.sorted.slice(0,cut.i), b = cut.sorted.slice(cut.i)
    const first = tree(a), second = tree(b)
    if (!first || !second) return null
    return {first:first,second:second,axis:cut.axis,gap:cut.gap,
            ratio:(bounds(a)[length]+cut.gap/2)/bounds(items)[length]}
}
function remove(node, id) {
    if (node.id) return node.id === id ? null : node
    node.first = remove(node.first,id)
    node.second = remove(node.second,id)
    return node.first && node.second ? node : node.first || node.second
}
function arrange(node, area, result) {
    if (node.id) { result[node.id] = area; return }
    const axis = node.axis, length = axis === "x" ? "w" : "h"
    const a = Object.assign({},area), b = Object.assign({},area)
    a[length] = Math.round(area[length]*node.ratio-node.gap/2)
    b[axis] += a[length]+node.gap
    b[length] -= a[length]+node.gap
    arrange(node.first,a,result)
    arrange(node.second,b,result)
}
function plan(items, source, target, side) {
    const original = {}
    for (const b of items) original[b.id] = b
    const layout = side !== "swap" && tree(items)
    if (layout) {
        const result = {}
        arrange(remove(layout,source),bounds(items),result)
        const horizontal = side === "left" || side === "right"
        const first = side === "left" || side === "top"
        const split = {axis:horizontal?"x":"y",ratio:.5,gap:layout.gap,
                       first:{id:first?source:target},second:{id:first?target:source}}
        arrange(split,result[target],result)
        if (Object.values(result).every(b=>b.w >= 140 && b.h >= 90))
            return {boxes:result,zone:side}
    }
    original[source] = items.find(b=>b.id===target)
    original[target] = items.find(b=>b.id===source)
    return {boxes:original,zone:"swap"}
}
