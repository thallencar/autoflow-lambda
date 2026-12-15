# AutoFlow Lambda — autenticação por CPF

Este repositório implementa a função AWS Lambda de autenticação dos clientes AutoFlow. A função valida o CPF, consulta a existência e o status do cliente no PostgreSQL e emite um JWT Bearer para clientes ativos.

Projeto relacionado: [API principal AutoFlow](https://github.com/thallencar/autoflow).

## Tecnologias

- Java 21
- AWS Lambda Java Core e Lambda Java Events
- PostgreSQL JDBC
- JWT com `java-jwt` (HMAC256)
- Maven e Maven Shade Plugin
- Terraform e AWS Provider
- Amazon API Gateway HTTP API
- Amazon RDS PostgreSQL
- GitHub Actions
- JUnit 5, Mockito e JaCoCo

## Arquitetura

```mermaid
flowchart LR
    Client[Cliente] -->|POST /auth/cpf| APIGW[API Gateway HTTP API]
    APIGW -->|Proxy v2| Lambda[AWS Lambda Java 21]

    subgraph LambdaRuntime[Runtime da Lambda]
        Lambda --> Handler[AuthCpfLambdaHandler]
        Handler --> UseCase[AutenticarPorCpfUseCase]
        UseCase --> CPF[CpfValidator]
        UseCase --> RepositoryPort[ClienteRepositoryPort]
        UseCase --> TokenPort[TokenProviderPort]
        RepositoryPort --> JDBC[JdbcClienteRepositoryAdapter]
        TokenPort --> HMAC[HmacJwtTokenProviderAdapter]
    end

    JDBC -->|JDBC| RDS[(Amazon RDS PostgreSQL)]
    HMAC -->|HMAC256| JWT[JWT Bearer]
    JWT --> Client
```

A implementação segue arquitetura hexagonal: o handler adapta o evento da AWS, o caso de uso aplica as regras e os adapters consultam o PostgreSQL e emitem o JWT.

## Pré-requisitos

- JDK 21 e Maven 3.9+
- Terraform 1.10.5 ou superior (o state usa locking nativo do S3)
- AWS Academy/Learner Lab ativo, ou conta AWS com permissões para S3, RDS, Lambda, API Gateway e Security Groups
- GitHub Actions habilitado
- Cliente PostgreSQL opcional, para consultar/inserir clientes de teste

## Configuração da Lambda

Handler:

```text
autoflowlambda.adapters.inbound.lambda.AuthCpfLambdaHandler::handleRequest
```

| Variável de ambiente | Obrigatória | Finalidade |
|---|---:|---|
| `DB_JDBC_URL` | Sim | URL JDBC do PostgreSQL |
| `DB_USER` | Sim | Usuário do banco |
| `DB_PASSWORD` | Sim | Senha do banco |
| `JWT_SECRET` | Sim | Segredo HMAC256 com pelo menos 32 caracteres |
| `JWT_TTL_SECONDS` | Não | Validade do JWT em segundos; padrão `3600` |

A Lambda consulta `tb_clientes` pelos campos `id_cliente`, `nr_documento` e `st_cliente`. O CPF recebido é normalizado para 11 dígitos antes da consulta. Apenas clientes com status `ATIVO` recebem token. `db/schema.sql` cria/adiciona `st_cliente` com padrão `ATIVO`; valores ausentes ou desconhecidos são tratados como inativos.

```sql
SELECT id_cliente, nr_documento, st_cliente
FROM tb_clientes
WHERE nr_documento = '<cpf-com-11-digitos>'
LIMIT 1;
```

O Terraform deste repositório provisiona o RDS de laboratório, a Lambda e uma API Gateway HTTP API. No desenho final do desafio, a infraestrutura do banco deve ser gerenciada pelo repositório dedicado ao banco. Não gerencie os mesmos recursos em dois states Terraform diferentes.

## Configuração inicial da AWS

### 1. Criar o bucket S3 do state

O bucket precisa existir antes de executar `terraform init`, pois o Terraform o utiliza para armazenar o state.

1. No console AWS, selecione a mesma região configurada em `AWS_REGION` (neste ambiente, `us-east-1`).
2. Acesse **Amazon S3 → Buckets → Create bucket**.
3. Use o nome `autoflow-lambda-tfstate`, se estiver disponível globalmente. Se não estiver, escolha um nome único e use esse nome em todos os passos seguintes.
4. Mantenha **Block all public access** ativado.
5. Habilite versionamento e criptografia padrão (SSE-S3).
6. Crie o bucket e não o apague enquanto o Terraform gerenciar a infraestrutura.

O backend usa a chave `autoflow-lambda/terraform.tfstate` e locking nativo do S3. O state contém configurações sensíveis. Versionamento permite recuperar versões anteriores do objeto, caso necessário.

> **Atenção:** se o bucket/state for perdido enquanto RDS, Lambda ou API Gateway ainda existirem, não execute `terraform apply`. Primeiro restaure o state ou importe todos os recursos existentes para o state novo; importar apenas alguns recursos não é suficiente.

### 2. Renovar credenciais AWS Academy no PowerShell

Inicie o laboratório AWS Academy e copie as credenciais temporárias em **AWS Details / Show**. Essas credenciais expiram. Abra um PowerShell na raiz do repositório ou na pasta `infra` e defina-as na sessão atual, substituindo os textos entre `< >` (não os digite literalmente):

```powershell
$env:AWS_ACCESS_KEY_ID = "<access key temporária>"
$env:AWS_SECRET_ACCESS_KEY = "<secret access key temporária>"
$env:AWS_SESSION_TOKEN = "<session token temporário>"
$env:AWS_REGION = "us-east-1"
```

Confirme que as credenciais estão válidas e apontam para a conta correta:

```powershell
aws sts get-caller-identity
```

Se receber `ExpiredToken` ou `InvalidClientTokenId`, renove as credenciais no AWS Academy e repita. As variáveis definidas no PowerShell não são compartilhadas com GitHub Actions. Quando o token expirar, atualize também os Secrets AWS do GitHub antes de iniciar uma nova execução da esteira.

### 3. Cadastrar GitHub Actions Secrets

Em **GitHub → Settings → Secrets and variables → Actions → New repository secret**, configure:

| Secret | Valor |
|---|---|
| `AWS_ACCESS_KEY_ID` | Access key temporária atual da AWS Academy |
| `AWS_SECRET_ACCESS_KEY` | Secret access key temporária atual |
| `AWS_SESSION_TOKEN` | Session token temporário atual |
| `AWS_REGION` | Região da infraestrutura, por exemplo `us-east-1` |
| `TF_STATE_BUCKET` | Nome do bucket S3, por exemplo `autoflow-lambda-tfstate` |
| `DB_PASSWORD` | Senha forte usada pelo RDS |
| `JWT_SECRET` | Segredo HMAC256 de pelo menos 32 caracteres |

O `JWT_SECRET` deve ser o mesmo usado pela aplicação principal para validar os tokens. Ao rotacioná-lo, atualize ambos os projetos; tokens assinados com o segredo anterior deixarão de ser válidos. O valor novo de `DB_PASSWORD` deve ser sincronizado entre Terraform, RDS, Lambda e GitHub Actions.

## Build e execução local

Compilar e rodar testes unitários:

```powershell
mvn clean test
```

Gerar o JAR de deploy:

```powershell
mvn clean package
Copy-Item target\autoflow-lambda-0.0.1-SNAPSHOT.jar target\lambda.jar -Force
```

O Terraform usa `target/lambda.jar`. `terraform apply` não compila o projeto; ao fazer deploy manual após alterar Java, gere e copie o JAR antes do plano Terraform.

Os testes unitários usam mocks e não precisam de banco ou rede. Para integração local, configure as variáveis `DB_JDBC_URL`, `DB_USER`, `DB_PASSWORD`, `JWT_SECRET` e opcionalmente `JWT_TTL_SECONDS`.

## Deploy

### Deploy pelo GitHub Actions

O workflow [`.github/workflows/deploy.yml`](.github/workflows/deploy.yml):

1. Faz checkout do código e configura Java 21.
2. Executa `mvn clean package` (incluindo os testes) e cria `target/lambda.jar`.
3. Configura credenciais AWS.
4. Inicializa o backend S3 e executa `terraform apply`.
5. Obtém o endpoint RDS e aplica `db/schema.sql`.
6. Exibe a saída `auth_api_url`.

O push dispara o workflow nas branches `master` e `bruna`. Também é possível executar manualmente em **Actions → Subir Lab AutoFlow → Run workflow**, selecionando uma dessas branches.

Antes do deploy, confirme que:

- o bucket S3 existe na região de `AWS_REGION`;
- os GitHub Secrets estão atualizados e as credenciais temporárias não expiraram;
- `DB_PASSWORD` e `JWT_SECRET` contêm os valores desejados;
- o state remoto é o state correto para esse ambiente.

### Deploy manual pelo PowerShell

Na raiz do repositório, gere o JAR. Configure as variáveis Terraform com os valores atuais e entre em `infra`:

```powershell
cd C:\caminho\para\autoflow-lambda
mvn clean package
Copy-Item target\autoflow-lambda-0.0.1-SNAPSHOT.jar target\lambda.jar -Force

$env:TF_VAR_aws_region = $env:AWS_REGION
$env:TF_VAR_db_password = "<senha atual desejada para o RDS>"
$env:TF_VAR_jwt_secret = "<JWT_SECRET atual da aplicação>"

cd .\infra
terraform init -reconfigure -backend-config="bucket=autoflow-lambda-tfstate" -backend-config="key=autoflow-lambda/terraform.tfstate" -backend-config="region=us-east-1" -backend-config="encrypt=true"
terraform state list
terraform plan
```

Substitua `autoflow-lambda-tfstate` e `us-east-1` se você escolheu outro bucket ou região. O `terraform plan` apenas mostra as mudanças; ele não as aplica. Pare se aparecer destruição, substituição de RDS/Lambda ou criação duplicada. Se o state estiver vazio, mas houver recursos existentes na AWS, recupere/import todos os recursos para o state antes de continuar.

Se o plano estiver correto, aplique:

```powershell
terraform apply
```

Revise novamente o plano e digite `yes` apenas se as ações forem esperadas. Se `DB_PASSWORD` mudar, o Terraform atualiza a senha do RDS e da Lambda; atualize o GitHub Secret para que deploys seguintes não revertam o valor.

Após o deploy, consulte os outputs:

```powershell
terraform output -raw auth_api_url
terraform output -raw rds_endpoint
```

## Testar autenticação

Use um CPF de teste matematicamente válido e cadastrado na tabela `tb_clientes` do **RDS usado pela Lambda**. O deploy aplica o schema, mas não migra automaticamente os registros de outro banco. O valor em `nr_documento` deve conter somente os 11 dígitos, e `st_cliente` deve ser `ATIVO`.

Na pasta `infra`, teste pelo PowerShell:

```powershell
$url = terraform output -raw auth_api_url
$body = @{ cpf = "12345678909" } | ConvertTo-Json -Compress
$body
Invoke-RestMethod -Uri $url -Method Post -ContentType "application/json" -Body $body
```

O comando deve retornar `accessToken` e `tokenType: Bearer`. `401` significa cliente não encontrado; `403`, cliente inativo; `400`, CPF inválido; `500`, erro interno/configuração ou conexão. Não publique o JWT retornado: ele é uma credencial Bearer.

## Swagger Editor e Postman

O contrato OpenAPI está em [`openapi.yaml`](./openapi.yaml). Para testar pelo [Swagger Editor](https://editor.swagger.io/):

1. Selecione **File → Import File** e escolha o `openapi.yaml` deste repositório.
2. Confira o servidor selecionado. Ele deve ser a URL base atual do API Gateway, sem `/auth/cpf`.
3. Em `POST /auth/cpf`, escolha **Try it out**, informe o CPF de teste cadastrado e execute.

O ID e a URL do API Gateway podem mudar se a API for destruída e recriada. Nesse caso, atualize `servers.url` no `openapi.yaml` com a URL base da saída `auth_api_url` (removendo o sufixo `/auth/cpf`) e reimporte o arquivo.

Este repositório não hospeda Swagger UI na AWS nem na porta 8080. O erro `418` com `server: IntelliJ IDEA` indica que o preview do IntelliJ está usando um servidor local/mock ou uma especificação antiga (por exemplo, uma URL com `api-id`), não o API Gateway. Importe a especificação atualizada e confira o **Request URL** antes de executar.

## API Gateway e rotas protegidas

O Terraform provisiona uma API Gateway HTTP API com a rota pública `POST /auth/cpf`, integrada à Lambda. Essa rota é pública porque é usada para obter o primeiro JWT. O proxy opcional para a aplicação Kubernetes pode ser habilitado após o ALB estar pronto, configurando as Actions Variables `ENABLE_APP_PROXY`, `APP_ALB_LISTENER_ARN`, `APP_VPC_LINK_SUBNET_IDS` e `APP_VPC_LINK_SECURITY_GROUP_IDS`. A API principal continua responsável por validar o JWT nas rotas protegidas.

## Segurança e limpeza

- Não versione credenciais AWS, senha do banco, `JWT_SECRET` ou tokens.
- Se um valor for exposto, revogue/rotacione-o e atualize os Secrets e serviços dependentes. Credenciais AWS Academy são temporárias.
- O RDS e a porta 5432 estão públicos no setup de laboratório atual para permitir que o runner GitHub aplique o schema. Isso é apenas para teste e não deve ser usado em produção.
- Mantenha o bucket de state privado, com criptografia e versionamento. Não o apague enquanto a infraestrutura for gerenciada pelo Terraform.
- `terraform destroy` remove recursos e dados do ambiente; revise a conta, o state e o plano de destruição antes de confirmar.

## Referências

- **Especificação OpenAPI deste repositório:** [`openapi.yaml`](./openapi.yaml)
- **Swagger UI da API principal em execução local:** [http://localhost:8080/swagger-ui/index.html](http://localhost:8080/swagger-ui/index.html)
- **Repositório da API principal:** [AutoFlow](https://github.com/thallencar/autoflow)
