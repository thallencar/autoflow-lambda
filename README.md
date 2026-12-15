# autoflow-lambda

Lambda Java para autenticação de clientes por CPF e emissão de JWT.

## Build

```powershell
mvn clean package
```

O artefato enviado ao AWS Lambda é:

```text
target/autoflow-lambda-0.0.1-SNAPSHOT.jar
```

## Configuração da Lambda

Runtime Java: **21** (Java 21). Handler:

```text
autoflowlambda.adapters.inbound.lambda.AuthCpfLambdaHandler::handleRequest
```

Variáveis de ambiente obrigatórias:

| Variável | Exemplo |
|---|---|
| `DB_JDBC_URL` | `jdbc:postgresql://host:5432/autoflow` |
| `DB_USER` | `autoflow` |
| `DB_PASSWORD` | senha do banco |
| `JWT_SECRET` | segredo forte com pelo menos 32 caracteres |
| `JWT_TTL_SECONDS` | `3600` (opcional) |

## Testes unitários e banco

Os testes unitários usam mocks e não acessam o banco nem a rede. Portanto, não é necessário configurar o Supabase para executar `mvn test`.

Para testar a integração real localmente, configure as variáveis de ambiente apontando para o mesmo PostgreSQL/Supabase usado pela aplicação:

```powershell
$env:DB_JDBC_URL="jdbc:postgresql://<host>:5432/postgres"
$env:DB_USER="<usuario>"
$env:DB_PASSWORD="<senha>"
$env:JWT_SECRET="<segredo-forte-com-32-caracteres>"
```

Nunca confirme senha ou segredo no Git. A senha enviada nesta conversa deve ser considerada exposta e rotacionada no Supabase antes do uso.

A tabela esperada no PostgreSQL:

```sql
CREATE TABLE clientes (
    id VARCHAR(255) PRIMARY KEY,
    cpf VARCHAR(11) NOT NULL UNIQUE,
    status VARCHAR(20) NOT NULL
);
```

## API Gateway

Crie uma rota `POST /auth/cpf` integrada à Lambda com proxy de integração:

```json
{
  "cpf": "52998224725"
}
```

Resposta de sucesso:

```json
{
  "accessToken": "<jwt>",
  "tokenType": "Bearer"
}
```

O API Gateway deve validar o token nas rotas protegidas por meio de um Authorizer JWT ou encaminhar o token para a API principal. Envie o valor retornado no cabeçalho `Authorization: Bearer <jwt>`.