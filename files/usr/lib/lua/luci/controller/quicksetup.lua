module("luci.controller.quicksetup", package.seeall)

function index()
    entry({"admin", "quicksetup"}, cbi("quicksetup"), _("الإعدادات السريعة"), 1).dependent = false
end
