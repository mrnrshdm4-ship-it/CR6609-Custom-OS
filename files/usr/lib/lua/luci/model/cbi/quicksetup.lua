local uci = require "luci.model.uci".cursor()
local sys = require "luci.sys"

m = Map("wireless", translate("الإعدادات السريعة"), translate("ضبط وضع التشغيل، الشبكة، البرودباند، وإعدادات الحماية بسهولة."))

s = m:section(NamedSection, "radio1", "wifi-device", translate("خيارات التشغيل والربط"))
s.addremove = false

-- التبويبات المطابقة للفيديو
s:tab("mode_tab", translate("إعدادات الشبكة والوضع"))
s:tab("ip_tab", translate("تخصيص الآيبي والربط"))
s:tab("pppoe_tab", translate("إعدادات البرودباند PPPoE"))
s:tab("reboot_tab", translate("إعادة التشغيل التلقائي"))
s:tab("reset_tab", translate("تعطيل زر الفورمات"))

-- 1. تبويب الوضع (AP / WDS مرسل / WDS مستقبل / Mesh)
op_mode = s:taboption("mode_tab", ListValue, "_op_mode", translate("الوضع"))
op_mode:value("ap", translate("بث (نقطة وصول AP)"))
op_mode:value("wds_ap", translate("مرسل WDS"))
op_mode:value("wds_sta", translate("مستقبل WDS"))
op_mode:value("mesh", translate("Mesh"))
op_mode.default = "ap"

ssid = s:taboption("mode_tab", Value, "_ssid", translate("اسم الشبكة / نقطة البث"))
ssid.default = "T6Gs_5G"

wifi_pass = s:taboption("mode_tab", Value, "_wifi_pass", translate("كلمة المرور (اتركها فارغة لشبكة مفتوحة)"))
wifi_pass.password = true

chan = s:taboption("mode_tab", ListValue, "_channel", translate("اختر قناة التردد (5GHz)"))
chan:value("auto", translate("تلقائي (Auto)"))
chan:value("36", "36 (5180 MHz)")
chan:value("40", "40 (5200 MHz)")
chan:value("44", "44 (5220 MHz)")
chan:value("48", "48 (5240 MHz)")
chan:value("149", "149 (5745 MHz)")
chan:value("153", "153 (5765 MHz)")
chan:value("157", "157 (5785 MHz)")
chan:value("161", "161 (5805 MHz)")

-- 2. تبويب IP
lan_ip = s:taboption("ip_tab", Value, "_lan_ip", translate("عنوان IP للجهاز"))
lan_ip.datatype = "ip4addr"
lan_ip.default = uci:get("network", "lan", "ipaddr") or "192.168.1.1"

-- 3. تبويب البرودباند PPPoE
pppoe_en = s:taboption("pppoe_tab", Flag, "_pppoe_en", translate("تفعيل اتصال البرودباند PPPoE"))
pppoe_user = s:taboption("pppoe_tab", Value, "_pppoe_user", translate("اسم المستخدم (الميكروتك)"))
pppoe_pass = s:taboption("pppoe_tab", Value, "_pppoe_pass", translate("كلمة المرور"))
pppoe_pass.password = true

-- 4. تبويب إعادة التشغيل التلقائي
auto_reboot = s:taboption("reboot_tab", ListValue, "_auto_reboot", translate("إعادة التشغيل كل"))
auto_reboot:value("0", translate("معطّل"))
auto_reboot:value("6", translate("6 ساعات"))
auto_reboot:value("12", translate("12 ساعة"))
auto_reboot:value("24", translate("24 ساعة"))

-- 5. تبويب تعطيل زر الفورمات
disable_reset = s:taboption("reset_tab", Flag, "_disable_reset", translate("تعطيل زر الفورمات الخارجي (لحماية الجهاز من السرقة)"))

-- تطبيق التغييرات عند الضغط على Save & Apply
function m.on_after_commit(self)
    local mode = op_mode:formvalue("radio1")
    local net_ssid = ssid:formvalue("radio1")
    local net_pass = wifi_pass:formvalue("radio1")
    local ch = chan:formvalue("radio1")
    local ip = lan_ip:formvalue("radio1")
    local p_en = pppoe_en:formvalue("radio1")
    local p_user = pppoe_user:formvalue("radio1")
    local p_pass = pppoe_pass:formvalue("radio1")
    local reb = auto_reboot:formvalue("radio1")
    local no_rst = disable_reset:formvalue("radio1")

    -- ضبط وضع الواي فاي
    if ch and ch ~= "" then
        uci:set("wireless", "radio1", "channel", ch)
    end

    uci:foreach("wireless", "wifi-iface", function(sec)
        if sec.device == "radio1" then
            local sname = sec[".name"]
            if mode == "ap" then
                uci:set("wireless", sname, "mode", "ap")
                uci:delete("wireless", sname, "wds")
                uci:set("wireless", sname, "ssid", net_ssid)
            elseif mode == "wds_ap" then
                uci:set("wireless", sname, "mode", "ap")
                uci:set("wireless", sname, "wds", "1")
                uci:set("wireless", sname, "ssid", net_ssid)
            elseif mode == "wds_sta" then
                uci:set("wireless", sname, "mode", "sta")
                uci:set("wireless", sname, "wds", "1")
                uci:set("wireless", sname, "ssid", net_ssid)
            elseif mode == "mesh" then
                uci:set("wireless", sname, "mode", "mesh")
                uci:set("wireless", sname, "mesh_id", net_ssid)
                uci:set("wireless", sname, "mesh_fwding", "1")
            end

            if net_pass and #net_pass >= 8 then
                uci:set("wireless", sname, "encryption", "psk2")
                uci:set("wireless", sname, "key", net_pass)
            else
                uci:set("wireless", sname, "encryption", "none")
                uci:delete("wireless", sname, "key")
            end
        end
    end)
    uci:commit("wireless")

    -- ضبط IP
    if ip and ip ~= "" then
        uci:set("network", "lan", "ipaddr", ip)
    end

    -- ضبط PPPoE
    if p_en == "1" and p_user and p_user ~= "" then
        uci:set("network", "wan", "proto", "pppoe")
        uci:set("network", "wan", "username", p_user)
        uci:set("network", "wan", "password", p_pass or "")
    end
    uci:commit("network")

    -- ضبط إعادة التشغيل التلقائي
    sys.call("sed -i '/reboot/d' /etc/crontabs/root 2>/dev/null")
    if reb and reb ~= "0" then
        sys.call("echo '0 */" .. reb .. " * * * sleep 70 && touch /etc/banner && reboot' >> /etc/crontabs/root")
    end
    sys.call("/etc/init.d/cron restart")

    -- تعطيل أو تفعيل زر الفورمات
    if no_rst == "1" then
        sys.call("chmod -x /etc/rc.button/reset 2>/dev/null")
    else
        sys.call("chmod +x /etc/rc.button/reset 2>/dev/null")
    end

    sys.call("(sleep 2; /etc/init.d/network reload; wifi reload) &")
end

return m
