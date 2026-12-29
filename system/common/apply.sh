#!/usr/bin/env bash
# Ajustes comuns a notebook e desktop: serviços que só sobem sob demanda.
# Safe to re-run. Usage: ./system/common/apply.sh
set -e
cd "$(dirname "${BASH_SOURCE[0]}")"

echo "==> Copiando regra polkit para /etc"
sudo install -Dm644 etc/polkit-1/rules.d/50-vpn-on-demand.rules /etc/polkit-1/rules.d/50-vpn-on-demand.rules
# Hook só existe no pacman (Arch); em outras distros o Proton é desabilitado
# de novo a cada execução deste script.
if command -v pacman >/dev/null; then
  sudo install -Dm644 etc/pacman.d/hooks/proton-vpn-on-demand.hook /etc/pacman.d/hooks/proton-vpn-on-demand.hook
fi

echo "==> Políticas do Chrome (privacidade e Memory Saver)"
sudo install -Dm644 etc/chrome-policies/work-browser.json /etc/opt/chrome/policies/managed/work-browser.json

echo "==> Políticas do LibreWolf (extensões e uBlock Origin)"
sudo install -Dm644 etc/librewolf/policies/policies.json /etc/librewolf/policies/policies.json

echo "==> Políticas do Firefox (filtros do uBlock Origin)"
sudo install -Dm644 etc/firefox/policies/policies.json /etc/firefox/policies/policies.json

echo "==> Serviços só sob demanda"
# CUPS e Avahi: ficam só os sockets (sobem quando algo usa a porta)
for unit in cups.service avahi-daemon.service; do
  systemctl cat "$unit" >/dev/null 2>&1 && sudo systemctl disable "$unit" || true
done
# cups.path starts cupsd at every boot (its trigger file always exists)
systemctl cat cups.path >/dev/null 2>&1 && sudo systemctl disable --now cups.path || true
for unit in cups.socket avahi-daemon.socket; do
  systemctl cat "$unit" >/dev/null 2>&1 && sudo systemctl enable "$unit" || true
done
# O disable acima apaga o alias dbus-org.freedesktop.Avahi.service, e é por ele
# que o D-Bus ativa o Avahi (cups-browsed, backend dnssd:// do CUPS, avahi-browse).
# Sem o alias, impressoras de rede somem ("Unable to locate printer").
# Recria só o alias: o Avahi continua sem subir no boot, mas sobe quando pedido.
avahi_unit=$(systemctl show -P FragmentPath avahi-daemon.service 2>/dev/null || true)
if [ -n "$avahi_unit" ]; then
  sudo ln -sfn "$avahi_unit" /etc/systemd/system/dbus-org.freedesktop.Avahi.service
  sudo systemctl daemon-reload
fi
# Nomes .local (ex.: EPSON7647AF.local) precisam do nss-mdns: o systemd-resolved
# não roda aqui, então sem ele o CUPS acha a impressora pelo Avahi mas não
# consegue resolver o host dela ("Unable to locate printer").
if ls /usr/lib*/libnss_mdns_minimal.so.2 >/dev/null 2>&1 \
   && ! grep -qE '^hosts:.*mdns' /etc/nsswitch.conf; then
  sudo sed -i -E 's/^(hosts:.*)\bresolve\b/\1mdns_minimal [NOTFOUND=return] resolve/' /etc/nsswitch.conf
fi
# para o cupsd atual; o socket sobe ele de novo quando algo for imprimir
# (cups.socket tem PartOf=cups.service e para junto, então é religado em seguida)
if systemctl is-active --quiet cups.service; then
  sudo systemctl stop cups.service
  sudo systemctl start cups.socket
fi
# VPNs: não iniciam no boot. Proton sobe via D-Bus quando o app pede,
# o WARP (warp-svc) sobe sob demanda pela função warp-cli do shell (.zshrc).
for unit in proton.VPN.service warp-svc.service; do
  systemctl cat "$unit" >/dev/null 2>&1 && sudo systemctl disable --now "$unit" || true
done

# Ícone de bandeja do WARP não é usado; mascarado para não aparecer
systemctl --user mask warp-taskbar.service >/dev/null 2>&1 || true

echo "Pronto."
