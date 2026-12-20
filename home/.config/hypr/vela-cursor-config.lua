if hl.plugin and hl.plugin.dynamic_cursors and hl.plugin.dynamic_cursors.shape_rule then
    local ok, prefs = pcall(require, "vela-cursor-values")
    if ok and type(prefs) == "table" then
        hl.config({plugin = {dynamic_cursors = prefs}})
    end
end
