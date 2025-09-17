resource "kubectl_manifest" "service" {
    depends_on = [kubectl_manifest.deployment]
    yaml_body = <<YAML
apiVersion: v1
kind: Service
metadata:
  name: api-service
  namespace: lanchonete-tc2
spec:
  selector:
    app: lanchonete-api
  ports:
    - protocol: TCP
      port: 80
      targetPort: 3000
  type: LoadBalancer
YAML
}