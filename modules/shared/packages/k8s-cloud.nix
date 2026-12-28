{pkgs}:
with pkgs; [
  awscli2
  docker
  fluxcd
  fluxcd-operator
  (google-cloud-sdk.withExtraComponents [google-cloud-sdk.components.gke-gcloud-auth-plugin])
  helmfile
  kubeconform
  kubecolor
  kubecm
  kubectl
  kubernetes-helm
  kustomize
  lazydocker
  opentofu
  skaffold
  sofka
  steampipe
  stern
  talhelper
  talosctl
  terraform
]
