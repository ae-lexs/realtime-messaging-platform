# What a project holds that is neither in the Terraform state, nor made by
# something in the state, nor there before any deploy (#159). The list is Cloud
# Asset Inventory's for the whole project: a kind nobody thought of is in it.
#   input       the assets: {assetType, name, resource: {data}}
#   $pid $num   the project's id and number
#   $state      [terraform show -json]
#   $parents    [[each GKE and Kafka cluster of the state, as its own API describes it]]
#   $objects    [{items}] per cluster read
#   $baseline   the lines of scripts/dev-baseline.txt
# Prints NAME<TAB>WINDOW. An asset is left out only for a reason written here;
# anything else is named, "-" when it has no deploy-window label.

def norm: ltrimstr("//") | gsub("projects/\($num)(?=/|$)"; "projects/\($pid)");
def under($o): . == $o or startswith($o + "/");
def link: tostring | sub("^https?://[^/]+/(compute/)?v1/"; "") | norm;
def res: (.resources // [])[], ((.child_modules // [])[] | res);
def words($re): [match($re; "g").string];

# ---- the state's own resources, as asset names. A type this can't translate is
# not matched, so its asset is named.
([$state[0].values.root_module // {} | res | select(.mode == "managed")]) as $managed
| ($managed | map(
    .values as $v
    | if (.type | startswith("google_compute_")) then "compute.googleapis.com/\($v.id)"
      elif .type == "google_service_account" then "iam.googleapis.com/projects/\($pid)/serviceAccounts/\($v.email)"
      else ({google_container_cluster: "container", google_managed_kafka_cluster: "managedkafka", google_redis_instance: "redis",
             google_secret_manager_secret: "secretmanager", google_artifact_registry_repository: "artifactregistry",
             google_firestore_database: "firestore", google_monitoring_dashboard: "monitoring"}[.type] // empty)
           | "\(.).googleapis.com/\($v.id)" end | norm)) as $own
| ($own | map(select(startswith("compute.googleapis.com/")) | ltrimstr("compute.googleapis.com/"))) as $net
# ---- what those make by themselves, each tied to its parent by what the parent says
| ($parents[0] | map(select(.selfLink // "" | test("container[.]googleapis[.]com")))) as $gke
| ($parents[0] | map(.bootstrapAddress // empty | sub("^[^.]+[.]"; ""))) as $kafka
| ($gke | map("gke-\(.name)-\(.id[0:8])-")) as $gke_names
| ($gke | map(.selfLink | link)) as $gke_paths
| [$objects[].items[] | select(.kind == "ConfigMap" and .metadata.namespace == "kube-system" and .metadata.name == "ingress-uid") | .data.uid // empty | select(length >= 8)] as $uids
| [$objects[].items[] | select(.kind == "Ingress") | .metadata.annotations // {} | to_entries[]
   | select(.key | startswith("ingress.kubernetes.io/")) | .value | words("k8s[0-9a-z]*-[0-9a-z-]+")[]] as $ingress
| ($baseline | split("\n") | map(sub("[ \t]*#.*$"; "") | select(length > 0) | gsub("PROJECT_ID"; $pid) | gsub("PROJECT_NUMBER"; $num))) as $before
| (map(select(.assetType == "iam.googleapis.com/ServiceAccount") | {(.resource.data.uniqueId // "" | tostring): .resource.data.email}) | add // {}) as $emails
# A service account is named by its address, not by the number the inventory uses.
| [.[] | .path = (.name | norm | if test("/serviceAccounts/[0-9]+") then
     capture("^(?<a>.*/serviceAccounts/)(?<i>[0-9]+)(?<r>.*)$") as $m | $m.a + ($emails[$m.i] // $m.i) + $m.r else . end)] as $all
| ($all | map(select(.assetType == "compute.googleapis.com/ForwardingRule") | .resource.data
     | (.description // "") as $d | select(any($kafka[]; . as $k | $d | endswith("." + $k))) | .name)) as $kafka_rules
| (reduce ($all[] | select(.assetType == "dns.googleapis.com/ManagedZone" or .assetType == "dns.googleapis.com/ResponsePolicy")) as $z ({}; .[$z.resource.data.id | tostring] = $z)) as $zones

| def in_state_net: (.network // "" | link) as $n | any($net[]; . == $n);
  def of_gke_dns: [.gkeClusters[]?, .privateVisibilityConfig.gkeClusters[]? | .gkeClusterName | norm] | length > 0 and all(.[]; . as $c | any($gke_paths[]; . == $c));
  def of_kafka_dns: (.dnsName // "") as $n | any($kafka[]; . + "." == $n);
  # "a and (b as $x | c)" keeps its inner parentheses: jq 1.6 and 1.7 group it differently without them.
  def made_by_state:
    (.assetType | sub("[.]googleapis[.]com"; "")) as $t | .path as $p | (.resource.data // {}) as $d | ($d.name // "") as $n | ($d.description // "") as $desc
    # The routes a network makes for itself, and for its peering.
    | ($t == "compute/Route" and ($n | test("^(default|peering)-route-")) and ($d | in_state_net))
    or ($t == "servicenetworking/Connection" and (($p | ltrimstr("servicenetworking.googleapis.com/")) as $q | any($net[]; . == $q)))
    # The address a router's NAT takes.
    or ($t == "compute/Address" and $d.purpose == "NAT_AUTO" and (($d.users // [] | map(link)) as $u | ($u | length > 0) and ($u - $net == [])))
    # Kafka's endpoints in the subnet: addresses, rules, their directory entries, its zone.
    or (($t == "compute/Address" or $t == "compute/ForwardingRule") and any($kafka[]; . as $k | $desc | endswith("." + $k)))
    or (($t == "servicedirectory/Service" or $t == "servicedirectory/Endpoint") and (($p | capture("/namespaces/goog-psc-default/services/(?<s>[^/]+)").s // "") as $s
        | any($kafka_rules[]; . == $s) or any($gke[]; . as $c | $s | startswith("gk3-\($c.name)-\($c.id[0:8])-"))))
    or ($t == "dns/ManagedZone" and ($d | of_kafka_dns or of_gke_dns)) or ($t == "dns/ResponsePolicy" and ($d | of_gke_dns))
    # GKE's firewall rules, and its nodes and disks where the project shows them.
    or ($t == "compute/Firewall" and ($d | in_state_net) and any($gke_names[]; . as $g | $n | startswith($g)))
    or (($t == "compute/Instance" or $t == "compute/Disk") and (($d.labels["goog-k8s-cluster-name"] // "") as $c | any($gke[]; .name == $c)))
    # The load balancer of an Ingress in the state's cluster, as the Ingress names it.
    or ($t == "compute/Firewall" and any($uids[]; "k8s-fw-l7--" + . == $n))
    or (($t | test("^compute/(BackendService|HealthCheck|NetworkEndpointGroup|UrlMap|TargetHttpProxy|TargetHttpsProxy|ForwardingRule|GlobalForwardingRule)$")) and any($ingress[]; . == $n))
    # A record or a rule belongs to its zone or policy. GKE's zones of one Google
    # Cloud zone are not in the inventory, only their records under cluster.local.
    or (($t == "dns/ResourceRecordSet" or $t == "dns/ResponsePolicyRule") and (($p | capture("/(managedZones|responsePolicies)/(?<z>[^/]+)/").z // "") as $z
        | if $zones[$z] then $zones[$z].resource.data | of_kafka_dns or of_gke_dns
          else ($gke | length > 0) and ($p | test("/locations/[a-z0-9-]+-[a-z]/managedZones/")) and ($n | test("(^|[.])cluster[.]local[.]$")) end));
  # What Google puts in a project, and what stays after a teardown by design.
  def given:
    (.assetType | sub("[.]googleapis[.]com"; "")) as $t | .path as $p | (.resource.data // {}) as $d | ($d.name // "") as $n
    | "projects/\($pid)/global/networks/default" as $default
    | ($t == "cloudresourcemanager/Project" or $t == "compute/Project" or $t == "cloudbilling/ProjectBillingInfo" or $t == "compute/InstanceSettings")
    or $t == "serviceusage/Service"   # an API that is on; Terraform leaves it on (disable_on_destroy)
    or (($t == "compute/Subnetwork" and $n == "default" or $t == "compute/Route" and ($n | startswith("default-route-"))) and ($d.network // "" | link) == $default)
    or any($before[]; . as $b | $p == ($b | rtrimstr("/*")) or ($b | endswith("/*")) and ($p | startswith($b | rtrimstr("*"))));

[$all[] | select((.path as $p | any($own[]; . as $o | $p | under($o))) or made_by_state or given | not)
  | {path, window: (.resource.data | (.labels // {})["deploy-window"] // (.resourceLabels // {})["deploy-window"] // "-")}]
| (map({(.path): true}) | add // {}) as $named
# What is under a named asset goes with it.
| .[] | select([.path | split("/") | range(3; length) as $i | .[0:$i] | join("/") | select($named[.])] == [])
| "\(.path)\t\(.window)"
