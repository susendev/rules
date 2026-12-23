// 用作 Clash Verge 订阅扩展脚本，Tailscale 节点由全局扩展提供。
function main(config) {
  const tailscale = config.proxies.find(proxy => proxy.type === 'tailscale')
  if (!tailscale) return config

  const name = tailscale.name
  config.dns['nameserver-policy']['+.ts.net'] = 'ts://' + name
  config.rules.unshift('DOMAIN-SUFFIX,ts.net,' + name)

  const rule = 'IP-CIDR,100.64.0.0/10,' + name + ',no-resolve'
  if (!config.rules.includes(rule)) config.rules.unshift(rule)
  return config
}
