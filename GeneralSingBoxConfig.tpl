{
  "log": {"level": "info", "timestamp": true},
  "endpoints": [
    {"type": "tailscale", "tag": "Tailscale", "state_directory": "tailscale"}
  ],
  "inbounds": [
    {"type": "tun", "tag": "tun-in", "address": ["172.31.255.1/30"], "mtu": 1500, "auto_route": true},
    {"type": "mixed", "tag": "mixed-in", "listen": "127.0.0.1", "listen_port": 7897}
  ],
  "http_clients": [
    {"tag": "rules"}
  ],
  "dns": {
    "servers": [
      {"type": "https", "tag": "ali", "server": "223.5.5.5", "tls": {"server_name": "dns.alidns.com"}},
      {"type": "https", "tag": "global", "server": "1.0.0.1", "detour": "🐟 漏网之鱼"},
      {"type": "tailscale", "tag": "magic", "endpoint": "Tailscale"},
      {"type": "fakeip", "tag": "fake", "inet4_range": "198.18.0.0/16"}
    ],
    "rules": [
      {"query_type": "AAAA", "action": "predefined", "rcode": "NOERROR"},
      {"preferred_by": "magic", "action": "route", "server": "magic"},
      {
        "type": "logical", "mode": "and",
        "rules": [
          {"query_type": "A"},
          {"inbound": "tun-in"},
          {
            "type": "logical", "mode": "or", "invert": true,
            "rules": [
              {"domain_suffix": ["lan", "ts.net", "tailscale.com", "tailscale.io"]},
              {"domain": "localhost.ptlogin2.qq.com"}
            ]
          }
        ],
        "action": "route", "server": "fake"
      },
      {"rule_set": "geosite-cn", "action": "route", "server": "ali"}
    ],
    "final": "global",
    "strategy": "ipv4_only"
  },
  "route": {
    "auto_detect_interface": {{ default(request.ios, "") != "1" }},
    "default_domain_resolver": {"server": "ali", "strategy": "ipv4_only"},
    "default_http_client": "rules",
    "rule_set": [
      {% for asn in [401518, 20473, 399358, 132203, 211157, 44907, 59930, 62014, 62041] %}
      {
        "type": "remote", "tag": "geoip-as{{ asn }}", "format": "binary",
        "url": "https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/asn/AS{{ asn }}.srs"
      },
      {% endfor %}
      {
        "type": "remote", "tag": "geosite-cn", "format": "binary",
        "url": "https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/geosite/cn.srs"
      },
      {
        "type": "remote", "tag": "geoip-cn", "format": "binary",
        "url": "https://testingcf.jsdelivr.net/gh/MetaCubeX/meta-rules-dat@sing/geo/geoip/cn.srs"
      }
    ],
    "rules": [
      {% if default(request.tailscale, "") == "1" %}
      {"inbound": "Tailscale", "network": ["tcp", "udp"], "ip_cidr": "127.0.0.1/32", "action": "route", "outbound": "DIRECT"},
      {% endif %}
      {"inbound": "Tailscale", "action": "reject"},
      {"port": 53, "action": "hijack-dns"},
      {"preferred_by": "Tailscale", "action": "route", "outbound": "Tailscale"},
      {"ip_cidr": "100.64.0.0/10", "action": "route", "outbound": "Tailscale"},
      {{ set("blocked", fetch(local.advertising_lite)) }}
      {% if default(request.block, "1") != "0" %}
      {{ append("blocked", "\n" + fetch(local.hijacking)) }}
      {% endif %}
      {{ split(blocked, "\n", "entries") }}
      {% for entry in entries %}
      {{ split(entry, ",", "fields") }}
      {% if startsWith(entry, "DOMAIN,") %}
      {{ set("blocked_rules.domain.-", at(fields, 1)) }}
      {% else if startsWith(entry, "DOMAIN-SUFFIX,") %}
      {{ set("blocked_rules.domain_suffix.-", at(fields, 1)) }}
      {% else if startsWith(entry, "DOMAIN-KEYWORD,") %}
      {{ set("blocked_rules.domain_keyword.-", at(fields, 1)) }}
      {% else if startsWith(entry, "IP-CIDR,") or startsWith(entry, "IP-CIDR6,") %}
      {{ set("blocked_rules.ip_cidr.-", at(fields, 1)) }}
      {% endif %}
      {% endfor %}
      {% for field, values in blocked_rules %}
      {"{{ field }}": {{ values }}, "action": "reject"},
      {% endfor %}
      {"rule_set": "geosite-cn", "action": "resolve", "server": "ali", "strategy": "ipv4_only"}
    ]
  },
  "experimental": {"cache_file": {"enabled": true, "store_fakeip": true}}
}
