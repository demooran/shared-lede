#!/usr/bin/env bash
set -e

# 1. اسم الجهاز (Hostname)
sed -i 's/OpenWrt/PROMAX/g; s/ImmortalWrt/PROMAX/g' package/base-files/files/bin/config_generate

# 2. تفعيل الراديو افتراضياً
WIFI_FILE="package/kernel/mac80211/files/lib/wifi/mac80211.sh"
[ -f "$WIFI_FILE" ] && sed -i 's/disabled=1/disabled=0/g' "$WIFI_FILE"

# 3. إعداد AP + Argon + الطاقة + تعطيل الخدمات في ملف uci-defaults واحد
mkdir -p package/base-files/files/etc/uci-defaults
cat << 'EOF' > package/base-files/files/etc/uci-defaults/99-ap-setup
#!/bin/sh

# إزالة WAN وإبقاء LAN ثابت بدون Gateway
uci -q delete network.wan
uci -q delete network.wan6
uci set network.lan.proto='static'
uci set network.lan.ipaddr='192.168.1.21'
uci set network.lan.netmask='255.255.255.0'
uci -q delete network.lan.gateway

# تعطيل DHCP و IPv6 على LAN
uci set dhcp.lan.ignore='1'
uci set dhcp.lan.dynamicdhcp='0'
uci set dhcp.lan.ra='disabled'
uci set dhcp.lan.dhcpv6='disabled'
uci set dhcp.lan.ndp='disabled'

# إعدادات الواي فاي (عزل العملاء + SSID + الطاقة)
uci -q set wireless.@wifi-device[0].disabled='0'
uci -q set wireless.@wifi-device[1].disabled='0'
uci -q set wireless.@wifi-device[0].country='PA'
uci -q set wireless.@wifi-device[1].country='PA'
uci -q set wireless.@wifi-device[0].txpower='38'
uci -q set wireless.@wifi-device[1].txpower='38'

uci -q set wireless.default_radio0.isolate='1'
uci -q set wireless.default_radio0.disassoc_low_ack='0'
uci -q set wireless.default_radio0.ssid='promax'
uci -q set wireless.default_radio0.encryption='none'

if uci -q get wireless.default_radio1 >/dev/null 2>&1; then
    uci -q set wireless.default_radio1.isolate='1'
    uci -q set wireless.default_radio1.disassoc_low_ack='0'
    uci -q set wireless.default_radio1.ssid='promax_5G'
    uci -q set wireless.default_radio1.encryption='none'
fi

# ثيم Argon واللغة
uci -q set luci.main.mediaurlbase='/luci-static/argon'
uci -q set luci.main.lang='en'
uci -q set argon.@global[0].bing_background='0'
uci -q set argon.@global[0].mode='normal'

# تعطيل الخدمات غير الضرورية (مع إبقاء SSH)
for svc in firewall eoip mwan3 odhcpd log dnsmasq; do
    [ -x "/etc/init.d/$svc" ] && "/etc/init.d/$svc" disable 2>/dev/null || true
done

uci commit network
uci commit dhcp
uci commit wireless
uci -q commit luci
uci -q commit argon
exit 0
EOF
chmod +x package/base-files/files/etc/uci-defaults/99-ap-setup

# 4. خلفية Argon (إن وجدت)
if [ -n "${GITHUB_WORKSPACE:-}" ] && [ -f "$GITHUB_WORKSPACE/bg.jpg" ]; then
    mkdir -p package/base-files/files/www/luci-static/argon/background/
    cp "$GITHUB_WORKSPACE/bg.jpg" package/base-files/files/www/luci-static/argon/background/bg.jpg
fi
