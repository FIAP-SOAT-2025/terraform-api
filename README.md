# Infraestrutura Terraform da API

Este projeto utiliza o Terraform para gerenciar a infraestrutura da API Lanchonete, que é implantada em um cluster Amazon EKS.

## Visão Geral do Projeto

Este projeto Terraform provisiona os seguintes recursos:

*   **Namespace do Kubernetes:** Um namespace dedicado para os recursos da API.
*   **Secrets do Kubernetes:** Para armazenar dados confidenciais, como credenciais de banco de dados. //TODO remover as secrets
*   **ConfigMap do Kubernetes:** Para armazenar dados de configuração não confidenciais.
*   **Implantação do Kubernetes:** Para implantar a aplicação da API Lanchonete.
*   **Serviço Kubernetes:** Para expor a API à Internet através de um LoadBalancer.
*   **Job de Migração de Banco de Dados:** Um Job do Kubernetes para executar migrações de banco de dados antes do início da aplicação.

## Pré-requisitos

Antes de começar, certifique-se de ter o seguinte instalado:

*   [Terraform](https://learn.hashicorp.com/tutorials/terraform/install-cli)
*   [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/cli-chap-install.html)
*   [kubectl](https://kubernetes.io/docs/tasks/tools/install-kubectl/)

Você também precisará ter suas credenciais da AWS configuradas.

## Configuração do Backend (S3 e DynamoDB)

Este projeto utiliza um bucket S3 para armazenar o estado do Terraform e uma tabela do DynamoDB para bloqueio de estado. Você precisará criar esses recursos em sua conta da AWS antes de poder implantar a infraestrutura.

**1. Crie o bucket S3:**

```bash
aws s3api create-bucket --bucket "terraform-state-tc3-g38-lanchonete-api" --region us-east-1
```

**2. Habilite o versionamento no bucket S3 (recomendado):**

```bash
aws s3api put-bucket-versioning --bucket "terraform-state-tc3-g38-lanchonete-api" --versioning-configuration Status=Enabled
```

**3. Crie a tabela do DynamoDB para bloqueio de estado:**

```bash
aws dynamodb create-table \
    --table-name "terraform-state-lock-table" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5
```


## Implantação e Destruição

Este projeto utiliza o GitHub Actions para automatizar a implantação e destruição da infraestrutura.

### Implantação

Para implantar a infraestrutura, você pode fazer um push para a branch `main` ou acionar manualmente o fluxo de trabalho `API Deploy` com a ação `apply`.

### Destruição

Para destruir a infraestrutura, você deve acionar manualmente o fluxo de trabalho `API Deploy` com a ação `destroy`.

## Variáveis de Entrada

A seguir estão as variáveis de entrada usadas neste projeto:

| Nome              | Descrição                               | Valor Padrão             |
| ----------------- | ----------------------------------------- | ------------------------ |
| `aws_region`      | A região da AWS para implantar os recursos    | `us-east-1`              |
| `projectName`     | O nome do projeto                   | `tc3-g38-lanchonete`     |
| `db_service_name` | O nome do serviço de banco de dados          | `postgres-db-service`    |
| `db_namespace`    | O namespace do banco de dados             | `lanchonete-db`          |

## Implantação do Kubernetes

A API é implantada como uma Implantação do Kubernetes com a seguinte configuração:

*   **Imagem:** `fealves/tc2:latest`
*   **Réplicas:** 1
*   **Porta do Contêiner:** 3000
*   **Sondas:** Sondas de prontidão e atividade são configuradas para verificar o endpoint `/health`.
*   **Variáveis de Ambiente:** A implantação usa um ConfigMap e um Segredo para injetar variáveis de ambiente.
*   **Limites de Recursos:** O contêiner possui solicitações e limites de recursos para CPU e memória.

```
