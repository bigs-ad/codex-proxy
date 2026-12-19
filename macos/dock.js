ObjC.import("Foundation");

// Keep native plist objects: Dock bookmarks contain binary data.
function run([mode, launcher, target, id, backup, fixture]) {
    const defaults = fixture ? null : $.NSUserDefaults.alloc.initWithSuiteName("com.apple.dock");
    const key = "persistent-apps";
    const original = fixture ? $.NSArray.arrayWithContentsOfFile(fixture) : defaults.arrayForKey(key);
    if (!original.js) throw Error("无法读取 Dock 固定项");
    const apps = original.mutableCopy;
    const url = path => ObjC.unwrap($.NSURL.fileURLWithPathIsDirectory(path, true).absoluteString);
    const get = (dict, name) => ObjC.unwrap(dict.objectForKey(name));
    let official = -1, proxy = -1;
    for (let i = 0; i < apps.count; i++) {
        const data = apps.objectAtIndex(i).objectForKey("tile-data");
        const file = data.objectForKey("file-data");
        if (!file.js) continue;
        const path = get(file, "_CFURLString");
        if (path === url(target)) official = i;
        if (path === url(launcher) && get(data, "bundle-identifier") === id) proxy = i;
    }
    const exists = $.NSFileManager.defaultManager.fileExistsAtPath(backup);
    if (mode === "install") {
        if (proxy !== -1) return;
        const saved = $.NSMutableDictionary.alloc.init;
        if (official !== -1) saved.setObjectForKey(apps.objectAtIndex(official), "tile");
        if (!saved.writeToFileAtomically(backup, true)) throw Error("无法备份 Dock 入口");
        const tile = $({
            "tile-type": "file-tile",
            "tile-data": {
                "file-label": "ChatGPT", "bundle-identifier": id,
                "file-data": {"_CFURLString": url(launcher), "_CFURLStringType": 15},
                "file-type": 41
            }
        });
        if (official === -1) apps.addObject(tile);
        else apps.replaceObjectAtIndexWithObject(official, tile);
    } else if (mode === "restore" && exists && proxy !== -1) {
        const saved = $.NSDictionary.dictionaryWithContentsOfFile(backup);
        if (!saved.js) throw Error("无法读取 Dock 备份");
        const tile = saved.objectForKey("tile");
        if (tile.js && official === -1) apps.replaceObjectAtIndexWithObject(proxy, tile);
        else apps.removeObjectAtIndex(proxy);
    } else return;
    if (fixture) {
        if (!apps.writeToFileAtomically(fixture, true)) throw Error("fixture write failed");
    } else {
        defaults.setObjectForKey(apps, key);
        if (!defaults.synchronize()) throw Error("Dock 写入失败");
    }
}
