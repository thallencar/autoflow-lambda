# AutoFlow Lambda — autenticação por CPF

Este repositório implementa a função AWS Lambda responsável por autenticar um cliente pelo CPF e emitir um token JWT. A Lambda valida o CPF, consulta o cliente no PostgreSQL e retorna um token Bearer com identificador, CPF e status do cliente.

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
    Client[Cliente / API Gateway] -->|POST CPF| APIGW[API Gateway]
    APIGW -->|Proxy de integração| Lambda[AWS Lambda Java 21]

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
    HMAC -->|HMAC256| JWT[Token JWT]
```

A implementação segue uma arquitetura hexagonal: o handler recebe o evento, o caso de uso aplica as regras e os adapters fazem a integração com PostgreSQL e JWT.

## Pré-requisitos

- JDK 21
- Maven 3.9+
- Conta AWS com credenciais válidas
- Terraform 1.x
- GitHub Actions Secrets configurados
- Acesso ao PostgreSQL utilizado pela Lambda

## Execução local

Compilar e executar os testes:

```powershell
mvn clean test
```

Gerar o JAR distribuível:

```powershell
mvn clean package
```

O artefato produzido e implantado pela pipeline é:

```text
target/autoflow-lambda-0.0.1-SNAPSHOT.jar
```

Para uma execução integrada, configure as variáveis obrigatórias no ambiente:

```powershell
$env:DB_JDBC_URL="jdbc:postgresql://<host>:5432/autoflow"
$env:DB_USER="<usuario>"
$env:DB_PASSWORD="<senha>"
$env:JWT_SECRET="<segredo-forte-com-pelo-menos-32-caracteres>"
$env:JWT_TTL_SECONDS="3600"
```

Os testes unitários utilizam mocks e não exigem banco ou rede.

## Configuração da Lambda

Handler configurado no AWS Lambda:

```text
autoflowlambda.adapters.inbound.lambda.AuthCpfLambdaHandler::handleRequest
```

| Variável | Obrigatória | Finalidade |
|---|---|---|
| `DB_JDBC_URL` | Sim | URL JDBC do PostgreSQL |
| `DB_USER` | Sim | Usuário do banco |
| `DB_PASSWORD` | Sim | Senha do banco |
| `JWT_SECRET` | Sim | Chave de assinatura HMAC256 |
| `JWT_TTL_SECONDS` | Não | Validade do token; padrão `3600` |

A consulta usa a tabela `tb_clientes` e lê o status persistido em `st_cliente`. O schema adiciona esse campo com `ATIVO` como padrão para registros existentes; a Lambda emite JWT somente quando o status armazenado for `ATIVO`. Valores ausentes ou desconhecidos são tratados como inativos.

```sql
SELECT id_cliente, nr_documento, st_cliente
FROM tb_clientes
WHERE nr_documento = ?
LIMIT 1;
```

Para testar um cliente inativo no banco:

```sql
UPDATE tb_clientes
SET st_cliente = 'INATIVO'
WHERE nr_documento = '<cpf-de-teste>';
```

Use o secret do GitHub `DB_PASSWORD` para a senha do banco. Não adicione credenciais ou segredos ao repositório.

## Deploy

### Deploy pelo GitHub Actions

O workflow [`.github/workflows/deploy.yml`](.github/workflows/deploy.yml) executa, nesta ordem:

1. Checkout do código.
2. Configuração do Java 21.
3. Compilação, execução dos testes e geração do JAR com Maven.
4. Configuração das credenciais AWS.
5. Inicialização do Terraform com state remoto no S3 e aplicação da infraestrutura.
6. Criação do RDS PostgreSQL, da Lambda e do API Gateway.
7. Aplicação/atualização do schema via `db/schema.sql`, incluindo a coluna de status.

Antes do primeiro deploy, crie na AWS um bucket S3 exclusivo para o state, habilite versionamento, criptografia padrão e bloqueio de acesso público. O state contém valores sensíveis da Lambda. A configuração usa locking nativo do S3 (Terraform 1.10+).

Configure os Secrets no GitHub:

- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`
- `AWS_SESSION_TOKEN`
- `AWS_REGION`
- `TF_STATE_BUCKET` (nome do bucket S3 criado para o state)
- `DB_PASSWORD`
- `JWT_SECRET` (mínimo de 32 caracteres)

Execute manualmente em **Actions > Subir Lab AutoFlow > Run workflow** ou faça push para `master` ou `bruna`. O job bloqueia deploy manual selecionado em qualquer outra branch.

### Deploy manual

```powershell
mvn clean package
Copy-Item target\autoflow-lambda-0.0.1-SNAPSHOT.jar target\lambda.jar
cd infra
$env:TF_VAR_db_password="<senha-do-banco>"
$env:TF_VAR_jwt_secret="<segredo-forte-com-pelo-menos-32-caracteres>"
$env:TF_VAR_aws_region="<mesma-regiao-configurada-em-AWS_REGION>"
$env:TF_STATE_BUCKET="<bucket-s3-de-state>"
terraform init -backend-config="bucket=$env:TF_STATE_BUCKET" -backend-config="region=$env:TF_VAR_aws_region" -backend-config="encrypt=true"
terraform plan
terraform apply
```

Se a Lambda, o RDS ou o security group já existirem, importe-os para o state remoto antes de aplicar, em vez de tentar criá-los novamente. Consulte os IDs/identificadores no console AWS; por exemplo:

```powershell
terraform import aws_lambda_function.auth_lambda autoflow-auth-lambda
terraform import aws_db_instance.autoflow_db autoflow-db
terraform import aws_security_group.rds_sg <security-group-id>
```

Após o deploy, a saída `auth_api_url` do Terraform informa a URL pública `.../auth/cpf`.

Para remover os recursos provisionados:

```powershell
cd infra
terraform destroy
```

## API Gateway e contrato da API

O Terraform provisiona uma API HTTP no API Gateway e integra a rota `POST /auth/cpf` diretamente à Lambda. A URL completa aparece na saída `auth_api_url` após o deploy. O endpoint recebe:

```text
POST /auth/cpf
Content-Type: application/json
```

Corpo:

```json
{"cpf":"52998224725"}
```

Sucesso — `200 OK`:

```json
{"accessToken":"<jwt>","tokenType":"Bearer"}
```

Erros:

- `400` — CPF inválido
- `401` — cliente não encontrado
- `403` — cliente inativo
- `500` — erro interno

Todas as respostas incluem `Content-Type: application/json` e `Access-Control-Allow-Origin: *`.

Essa rota de autenticação é pública por definição: ela é usada para obter o primeiro JWT. O proxy opcional da aplicação pode ser habilitado após o deploy do ALB no cluster, configurando as Actions Variables `ENABLE_APP_PROXY=true`, `APP_ALB_LISTENER_ARN`, `APP_VPC_LINK_SUBNET_IDS` e `APP_VPC_LINK_SECURITY_GROUP_IDS`. As duas rotas `ANY /{proxy+}` e `ANY /` passam pelo VPC Link para o ALB; a API principal continua responsável por validar o JWT nas rotas protegidas. Sem essas variáveis, o Gateway expõe somente a rota de autenticação.

## Swagger e Postman

- **Especificação OpenAPI:** [`openapi.yaml`](./openapi.yaml) (importe no [Swagger Editor](https://editor.swagger.io/) ou no Postman).
- **Swagger da API principal:** [http://localhost:8080/swagger-ui/index.html](http://localhost:8080/swagger-ui/index.html)
- **Documentação da API principal:** [README da API AutoFlow](https://github.com/thallencar/autoflow#-execução)
- A Lambda não hospeda Swagger UI; a especificação OpenAPI deste repositório documenta seu endpoint.
