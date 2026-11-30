"""Delivery diagram - from commit to production (CI, DevSecOps, GitOps).

Render: make diagrams   (output: docs/diagrams/delivery.png)
Library: https://diagrams.mingrammer.com
"""

from diagrams import Cluster, Diagram, Edge
from diagrams.aws.compute import EKS, EC2ContainerRegistry
from diagrams.onprem.client import User
from diagrams.onprem.container import Docker
from diagrams.onprem.gitops import ArgoCD
from diagrams.onprem.security import Trivy
from diagrams.onprem.vcs import Github
from diagrams.programming.language import Nodejs

GRAPH = {
    "fontname": "Helvetica-Bold",
    "pad": "0.3",
    "nodesep": "0.5",
    "ranksep": "1.1",
    "bgcolor": "white",
}
NODE = {"fontsize": "13", "fontname": "Helvetica"}
FLOW = {"color": "#1f6feb", "penwidth": "2.5"}

with Diagram(
    "",
    filename="docs/diagrams/delivery",
    outformat="png",
    show=False,
    direction="LR",
    graph_attr=GRAPH,
    node_attr=NODE,
):
    dev = User("Developer")
    pr = Github("Pull request")

    with Cluster("CI · GitHub Actions"):
        tests = Nodejs("Tests")
        scans = Trivy("Security\nscans")
        build = Docker("Build\n+ SBOM")

    registry = EC2ContainerRegistry("GHCR · ECR")

    release = Github("Release\nvX.Y.Z")
    argocd = ArgoCD("ArgoCD")
    eks = EKS("EKS prod")

    dev >> Edge(**FLOW) >> pr >> Edge(**FLOW) >> tests >> Edge(**FLOW) >> scans >> Edge(**FLOW) >> build
    build >> Edge(**FLOW) >> registry >> Edge(**FLOW) >> release >> Edge(**FLOW) >> argocd >> Edge(**FLOW) >> eks
