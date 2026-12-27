# What a cluster holds that GKE didn't put there itself (#159), from
# `kubectl get <every kind> -A -o json --show-managed-fields`.
# Prints NAMESPACE/KIND/NAME<TAB>WINDOW, "-" for no namespace and for no label.
#
# Told apart by who wrote each object (metadata.managedFields), not by its kind:
# a kind nobody thought of is named. What this can't place is named too.

# A person's tool wrote it. Bare "kubectl" is a server-side apply; GKE uses it
# for its own namespace and its system:gke-* roles.
def by_hand: [.metadata.managedFields[]?.manager] as $m | .metadata.name as $n
  | any($m[]; test("^(kubectl-.+|helm.*|terraform.*)$"; "i"))
    or (any($m[]; . == "kubectl") and ($n == "kube-system" or ($n | startswith("system:gke-")) | not));
# Only the control plane wrote it: what it makes by itself, or from another object.
def by_plane: [.metadata.managedFields[]?.manager] | length > 0
  and all(.[]; test("^(kubelet|glbc|kube-(apiserver|controller-manager|scheduler|addon-manager)|clusterrole-aggregation-controller|cloud-controller-manager|(gke|gcp|vpa|cilium)-.+|cilium|cluster-autoscaler|node-problem-detector|pod_nanny|api-priority-and-fairness-.+)$"));
# GKE's own namespaces. Autopilot refuses a user's writes there.
def in_gke: (if .kind == "Namespace" then .metadata.name else .metadata.namespace // "-" end)
  | test("^(kube-system|kube-public|kube-node-lease|gke-managed-.*|gke-gmp-system|gmp-system|gmp-public)$");
def group: .apiVersion // "" | if contains("/") then split("/")[0] else "" end;
def gke_group: test("(^|[.])(gke[.]io|cloud[.]google[.]com|cilium[.]io|googleapis[.]com)$");
def gke_labelled: .metadata.labels // {} | has("addonmanager.kubernetes.io/mode") or has("components.gke.io/component-name");
# What every cluster and every namespace has, by exact kind and name.
def given: .kind as $k | .metadata.name as $n | (.metadata.namespace // "-") as $ns
  | ($k == "Namespace" and $n == "default") or ($k == "ServiceAccount" and $n == "default")
    or ($k == "Service" and $ns == "default" and $n == "kubernetes") or ($k == "ConfigMap" and $n == "kube-root-ca.crt")
    or ($k == "GatewayClass" and ($n | startswith("gke-")))
    # Records of other objects, that hold nothing themselves.
    or ($k == "Event" or $k == "Lease" or $k == "Node" or $k == "ComponentStatus" or $k == "ServiceNetworkEndpointGroup")
    or ($k == "CustomResourceDefinition" and ($n | split(".")[1:] | join(".") | gke_group or test("(^|[.])(x-)?k8s[.]io$")));

([.items[].metadata.uid // empty] | map({(.): true}) | add // {}) as $here
| .items[]
| select(by_hand or (
    (in_gke or gke_labelled or by_plane or given
     or ((.metadata.namespace // "") == "" and (group | gke_group))
     or any(.metadata.ownerReferences[]?.uid; $here[.])) | not))
| "\(.metadata.namespace // "" | if . == "" then "-" else . end)/\(.kind)/\(.metadata.name)\t\(.metadata.labels["deploy-window"] // "-")"
