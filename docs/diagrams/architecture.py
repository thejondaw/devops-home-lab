"""Architecture diagram - request path & GitOps on AWS.

Render: make diagrams   (output: docs/diagrams/architecture.png)
Library: https://diagrams.mingrammer.com
"""

from diagrams import Cluster, Diagram, Edge
from diagrams.aws.database import RDS
from diagrams.aws.management import Cloudwatch
from diagrams.aws.network import ALB, CloudFront
from diagrams.aws.security import SecretsManager
from diagrams.aws.storage import Backup
from diagrams.k8s.compute import Pod
from diagrams.onprem.client import Users
from diagrams.onprem.gitops import ArgoCD
from diagrams.onprem.monitoring import Grafana
from diagrams.onprem.vcs import Github

GRAPH = {
    "fontsize": "20",
    "fontname": "Helvetica-Bold",
    "labelloc": "t",
    "pad": "0.3",
    "nodesep": "0.6",
    "ranksep": "0.8",
    "bgcolor": "white",
}
NODE = {"fontsize": "13", "fontname": "Helvetica"}
REQUEST = {"color": "#1f6feb", "penwidth": "2.5"}
CONTROL = {"color": "#8b949e", "style": "dashed", "penwidth": "1.5"}

with Diagram(
    "",
    filename="docs/diagrams/architecture",
    outformat="png",
    show=False,
    direction="LR",
    graph_attr=GRAPH,
    node_attr=NODE,
):
    users = Users("Users")

    with Cluster("AWS"):
        cdn = CloudFront("CloudFront\nHTTPS")

        with Cluster("VPC · 2 AZ"):
            alb = ALB("ALB\nCloudFront only")

            with Cluster("EKS · SPOT"):
                web = Pod("web ×2")
                api = Pod("api ×2")
                argocd = ArgoCD("ArgoCD\napps & add-ons")
                grafana = Grafana("Grafana")

            db = RDS("PostgreSQL\nRDS")

        secrets = SecretsManager("Secrets Manager\n(DB password)")
        cloudwatch = Cloudwatch("CloudWatch\nmetrics, logs, alarms")
        backup = Backup("AWS Backup\noutlives destroy")

    github = Github("GitHub\n(GitOps source)")

    # Request path - one straight line
    users >> Edge(**REQUEST) >> cdn >> Edge(**REQUEST) >> alb >> Edge(**REQUEST) >> web
    web >> Edge(**REQUEST) >> api >> Edge(**REQUEST) >> db

    # GitOps & secrets - dashed, don't affect layout
    github >> Edge(constraint="false", **CONTROL) >> argocd
    argocd >> Edge(constraint="false", **CONTROL) >> web
    argocd >> Edge(constraint="false", **CONTROL) >> api
    secrets >> Edge(constraint="false", **CONTROL) >> api
    cloudwatch >> Edge(constraint="false", **CONTROL) >> grafana
    db >> Edge(constraint="false", **CONTROL) >> backup
