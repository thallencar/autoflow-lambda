package autoflowlambda.application.usecase;

import autoflowlambda.application.validator.CpfValidator;
import autoflowlambda.domain.exception.ClienteInativoException;
import autoflowlambda.domain.exception.ClienteNaoEncontradoException;
import autoflowlambda.domain.exception.CpfInvalidoException;
import autoflowlambda.domain.model.Cliente;
import autoflowlambda.domain.model.TokenProviderPort;
import autoflowlambda.ports.inbound.AutenticarPorCpfUseCase;
import autoflowlambda.ports.outbound.ClienteRepositoryPort;

public class AutenticarPorCpfUseCaseImpl implements AutenticarPorCpfUseCase {

    private final CpfValidator cpfValidator;
    private final ClienteRepositoryPort clienteRepository;
    private final TokenProviderPort tokenProvider;

    public AutenticarPorCpfUseCaseImpl(
            CpfValidator cpfValidator,
            ClienteRepositoryPort clienteRepository,
            TokenProviderPort tokenProvider
    ) {
        this.cpfValidator = cpfValidator;
        this.clienteRepository = clienteRepository;
        this.tokenProvider = tokenProvider;
    }

    @Override
    public String executar(String cpfRaw) {
        String cpf = cpfValidator.normalizar(cpfRaw);
        if (!cpfValidator.isValido(cpf)) {
            throw new CpfInvalidoException("CPF inválido");
        }

        Cliente cliente = clienteRepository.buscarPorCpf(cpf)
                .orElseThrow(() -> new ClienteNaoEncontradoException("Cliente não encontrado"));

        if (!cliente.isAtivo()) {
            throw new ClienteInativoException("Cliente inativo");
        }

        return tokenProvider.gerarToken(cliente);
    }
}
