package autoflowlambda.adapters.outbound.security;

import autoflowlambda.domain.model.Cliente;
import autoflowlambda.domain.model.TokenProviderPort;
import com.auth0.jwt.JWT;
import com.auth0.jwt.algorithms.Algorithm;

import java.time.Instant;

public class HmacJwtTokenProviderAdapter implements TokenProviderPort {

    private final Algorithm algorithm;
    private final long ttlSeconds;

    public HmacJwtTokenProviderAdapter(String secret, long ttlSeconds) {
        if (secret == null || secret.isBlank()) {
            throw new IllegalArgumentException("JWT_SECRET não configurado");
        }
        this.algorithm = Algorithm.HMAC256(secret);
        this.ttlSeconds = ttlSeconds;
    }

    @Override
    public String gerarToken(Cliente cliente) {
        Instant now = Instant.now();
        Instant expiresAt = now.plusSeconds(ttlSeconds);

        return JWT.create()
                .withSubject(cliente.id())
                .withClaim("cpf", cliente.cpf())
                .withClaim("status", cliente.status() != null ? cliente.status().name() : "")
                .withIssuedAt(now)
                .withExpiresAt(expiresAt)
                .sign(algorithm);
    }
}
