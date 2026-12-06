package autoflowlambda.domain.enums;

public enum StatusCliente {
    ATIVO,
    INATIVO,
    BLOQUEADO;

    public static StatusCliente fromString(String value) {
        if (value == null || value.isBlank()) {
            return INATIVO;
        }
        return switch (value.trim().toUpperCase()) {
            case "ATIVO", "ACTIVE" -> ATIVO;
            case "BLOQUEADO", "BLOCKED" -> BLOQUEADO;
            default -> INATIVO;
        };
    }

    public boolean isAtivo() {
        return this == ATIVO;
    }
}
