#!/usr/bin/env bash
# (Re)start the Gateway port-forward on 8080 in the background
pkill -f "kubectl.*port-forward.*8080:80" 2>/dev/null
sleep 1
SVC=$(kubectl get svc -n envoy-gateway-system \
  --selector=gateway.envoyproxy.io/owning-gateway-name=main-gateway \
  -o jsonpath='{.items[0].metadata.name}')
[ -z "$SVC" ] && { echo "Gateway service not found - is the cluster up?"; exit 1; }
nohup kubectl -n envoy-gateway-system port-forward "service/$SVC" 8080:80 >/tmp/port-forward.log 2>&1 &
sleep 3
echo "port-forward started (log: /tmp/port-forward.log)"
