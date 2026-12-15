package autoflowlambda.adapters.config;

import autoflowlambda.adapters.outbound.persistence.JdbcClienteRepositoryAdapter;
import autoflowlambda.adapters.outbound.security.HmacJwtTokenProviderAdapter;
import autoflowlambda.application.usecase.AutenticarPorCpfUseCaseImpl;
import autoflowlambda.application.validator.CpfValidator;
import autoflowlambda.ports.inbound.AutenticarPorCpfUseCase;

public class LambdaConfig {

    private LambdaConfig() {}

    public static AutenticarPorCpfUseCase criarAutenticarPorCpfUseCase() {
        String jdbcUrl = System.getenv("DB_JDBC_URL");
        String dbUser = System.getenv("DB_USER");
        String dbPassword = System.getenv("DB_PASSWORD");
        String jwtSecret = System.getenv("JWT_SECRET");

        exigirConfiguracao("DB_JDBC_URL", jdbcUrl);
        exigirConfiguracao("DB_USER", dbUser);
        exigirConfiguracao("DB_PASSWORD", dbPassword);
        exigirConfiguracao("JWT_SECRET", jwtSecret);

        long ttlSeconds;
        try {
            ttlSeconds = Long.parseLong(
                    System.getenv().getOrDefault("JWT_TTL_SECONDS", "3600")
            );
            if (ttlSeconds <= 0) {
                throw new IllegalArgumentException("JWT_TTL_SECONDS deve ser maior que zero");
            }
        } catch (NumberFormatException e) {
            throw new IllegalArgumentException("JWT_TTL_SECONDS deve ser um número inteiro", e);
        }

        var cpfValidator = new CpfValidator();
        var repository = new JdbcClienteRepositoryAdapter(jdbcUrl, dbUser, dbPassword);
        var tokenProvider = new HmacJwtTokenProviderAdapter(jwtSecret, ttlSeconds);

        return new AutenticarPorCpfUseCaseImpl(cpfValidator, repository, tokenProvider);
    }

    private static void exigirConfiguracao(String nome, String valor) {
        if (valor == null || valor.isBlank()) {
            throw new IllegalArgumentException("Variável de ambiente obrigatória não configurada: " + nome);
        }
    }
}
