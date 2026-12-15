package autoflowlambda.ports.outbound;

import autoflowlambda.domain.model.Cliente;

import java.util.Optional;

public interface ClienteRepositoryPort {
    Optional<Cliente> buscarPorCpf(String cpfNormalizado);
}
