package autoflowlambda.domain.model;

import autoflowlambda.domain.enums.StatusCliente;

public record Cliente(String id, String cpf, StatusCliente status) {

    public boolean isAtivo() {
        return status != null && status.isAtivo();
    }
}
