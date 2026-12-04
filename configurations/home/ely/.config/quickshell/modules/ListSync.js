.pragma library

// Mirrors a JS array into a ListModel incrementally, so views keep their
// delegates (and can animate additions and moves) instead of rebuilding
// everything whenever the array is recomputed.
//
// The model holds two roles: `key` (string) and `rev` (bumped when the item
// behind a key is replaced). The items themselves live in `cache` (key ->
// item); delegates read them with
//     readonly property var modelData: { rev; return cache[key]; }
// `cache` is mutated in place on purpose: no change signal, so a delegate on
// its way out keeps the item it already read.
function sync(model, cache, items, keyOf) {
    // Repeated keys (same SSID on two bands...) get an occurrence suffix
    const seen = {};
    const keys = items.map(item => {
        const key = String(keyOf(item));
        const n = seen[key] = (seen[key] ?? 0) + 1;
        return n > 1 ? key + "#" + n : key;
    });

    for (let i = model.count - 1; i >= 0; --i) {
        if (!keys.includes(model.get(i).key))
            model.remove(i);
    }
    for (const key of Object.keys(cache)) {
        if (!keys.includes(key))
            delete cache[key];
    }

    // Rows before i already match, so the row for keys[i] is at i or later
    for (let i = 0; i < items.length; ++i) {
        const key = keys[i];
        let row = -1;
        for (let j = i; j < model.count; ++j) {
            if (model.get(j).key === key) {
                row = j;
                break;
            }
        }
        if (row < 0) {
            cache[key] = items[i];
            model.insert(i, { key: key, rev: 0 });
            continue;
        }
        if (row !== i)
            model.move(row, i, 1);
        if (cache[key] !== items[i]) {
            cache[key] = items[i];
            model.setProperty(i, "rev", model.get(i).rev + 1);
        }
    }
}
