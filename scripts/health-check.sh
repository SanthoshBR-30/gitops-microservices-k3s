#!/usr/bin/env bash
# Quick health check for the k3s GitOps stack
ok()  { echo "OK    $1"; }
bad() { echo "FAIL  $1"; }

# bail out early if the cluster is unreachable
kubectl get nodes >/dev/null 2>&1 || { echo "FAIL  cluster unreachable (start it with: sudo systemctl start k3s, then wait ~2 min)"; exit 1; }

# 1. node
kubectl get nodes --no-headers 2>/dev/null | grep -q " Ready" && ok "node Ready" || bad "node not Ready (is k3s running?)"

# 2. argocd app
APP=$(kubectl get application boutique-app -n argocd -o jsonpath='{.status.sync.status}/{.status.health.status}' 2>/dev/null)
[ "$APP" = "Synced/Healthy" ] && ok "boutique-app $APP" || bad "boutique-app is '$APP' (want Synced/Healthy)"

# 3. unhealthy pods
BADPODS=$(kubectl get pods -A --no-headers 2>/dev/null | grep -vE "Running|Completed")
[ -z "$BADPODS" ] && ok "all pods Running/Completed" || { bad "unhealthy pods:"; echo "$BADPODS"; }

# 4. image updater and loki
kubectl get pods -n argocd --no-headers 2>/dev/null | grep image-updater | grep -q "1/1.*Running" && ok "image updater running" || bad "image updater not running"
kubectl get pod loki-0 -n loki --no-headers 2>/dev/null | grep -q "2/2.*Running" && ok "loki running" || bad "loki not running"

# 5. HPA
echo "INFO  hpa $(kubectl get hpa frontend-hpa -n boutique-app -o jsonpath='current={.status.currentReplicas} desired={.status.desiredReplicas} max={.spec.maxReplicas}' 2>/dev/null)"

# 6. routes through the port-forward on 8080
for h in app argocd grafana prometheus; do
  C=$(curl -s -o /dev/null -m 5 -w "%{http_code}" -H "Host: $h.localtest.me" http://127.0.0.1:8080/ 2>/dev/null)
  case "$C" in 200|301|302|307) ok "$h.localtest.me:8080 -> $C" ;; *) bad "$h.localtest.me:8080 -> $C (is the port-forward running?)" ;; esac
done

# 7. free space on C: (seen from WSL)
FREE=$(df -BG /mnt/c 2>/dev/null | awk 'NR==2{gsub("G","",$4); print $4}')
if [ -n "$FREE" ] && [ "$FREE" -ge 4 ]; then ok "C: free ${FREE}G"; else bad "C: free '${FREE}'G (want >= 4G)"; fi
