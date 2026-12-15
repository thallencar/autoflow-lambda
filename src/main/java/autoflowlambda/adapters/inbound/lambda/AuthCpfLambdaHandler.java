package autoflowlambda.adapters.inbound.lambda;

import autoflowlambda.adapters.config.LambdaConfig;
import autoflowlambda.domain.exception.ClienteInativoException;
import autoflowlambda.domain.exception.ClienteNaoEncontradoException;
import autoflowlambda.domain.exception.CpfInvalidoException;
import autoflowlambda.ports.inbound.AutenticarPorCpfUseCase;
import com.amazonaws.services.lambda.runtime.Context;
import com.amazonaws.services.lambda.runtime.RequestHandler;

import java.nio.charset.StandardCharsets;
import java.util.Base64;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class AuthCpfLambdaHandler implements RequestHandler<Map<String, Object>, Map<String, Object>> {

    private static final Pattern CPF_JSON_PATTERN = Pattern.compile("\"cpf\"\\s*:\\s*\"([^\"]+)\"");
    private final AutenticarPorCpfUseCase autenticarPorCpfUseCase;

    public AuthCpfLambdaHandler() {
        this(LambdaConfig.criarAutenticarPorCpfUseCase());
    }

    public AuthCpfLambdaHandler(AutenticarPorCpfUseCase autenticarPorCpfUseCase) {
        this.autenticarPorCpfUseCase = autenticarPorCpfUseCase;
    }

    @Override
    public Map<String, Object> handleRequest(Map<String, Object> input, Context context) {
        try {
            String body = input != null && input.get("body") != null
                    ? input.get("body").toString()
                    : "";
            if (input != null && Boolean.TRUE.equals(input.get("isBase64Encoded"))) {
                body = new String(Base64.getDecoder().decode(body), StandardCharsets.UTF_8);
            }

            String cpf = input != null && input.get("cpf") != null
                    ? input.get("cpf").toString()
                    : extrairCpfDoBody(body);
            String token = autenticarPorCpfUseCase.executar(cpf);

            return resposta(200, "{\"accessToken\":\"" + token + "\",\"tokenType\":\"Bearer\"}");
        } catch (CpfInvalidoException e) {
            return resposta(400, "{\"message\":\"" + e.getMessage() + "\"}");
        } catch (ClienteNaoEncontradoException e) {
            return resposta(401, "{\"message\":\"" + e.getMessage() + "\"}");
        } catch (ClienteInativoException e) {
            return resposta(403, "{\"message\":\"" + e.getMessage() + "\"}");
        } catch (Exception e) {
            if (context != null && context.getLogger() != null) {
                context.getLogger().log("Erro inesperado na autenticação: " + e);
            }
            return resposta(500, "{\"message\":\"Erro interno ao autenticar\"}");
        }
}

private String extrairCpfDoBody(String body) {
    Matcher matcher = CPF_JSON_PATTERN.matcher(body);
    return matcher.find() ? matcher.group(1) : "";
}

private Map<String, Object> resposta(int statusCode, String jsonBody) {
    Map<String, Object> response = new LinkedHashMap<>();
    response.put("statusCode", statusCode);
    response.put("headers", Map.of(
            "Content-Type", "application/json",
            "Access-Control-Allow-Origin", "*"
   ));
    response.put("body", jsonBody);
    return response;
}
}