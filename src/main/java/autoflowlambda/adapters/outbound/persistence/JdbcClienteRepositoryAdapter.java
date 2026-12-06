package autoflowlambda.adapters.outbound.persistence;

import autoflowlambda.domain.enums.StatusCliente;
import autoflowlambda.domain.model.Cliente;
import autoflowlambda.ports.outbound.ClienteRepositoryPort;

import java.sql.*;
import java.util.Optional;

public class JdbcClienteRepositoryAdapter implements ClienteRepositoryPort {

    private final String jdbcUrl;
    private final String username;
    private final String password;

    public JdbcClienteRepositoryAdapter(String jdbcUrl, String username, String password) {
        this.jdbcUrl = jdbcUrl;
        this.username = username;
        this.password = password;
    }

    @Override
    public Optional<Cliente> buscarPorCpf(String cpfNormalizado) {
        String sql = "SELECT id, cpf, status FROM clientes WHERE cpf = ? LIMIT 1";

        try (Connection conn = DriverManager.getConnection(jdbcUrl, username, password);
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setString(1, cpfNormalizado);

            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    return Optional.empty();
                }

                StatusCliente status = StatusCliente.fromString(rs.getString("status"));
                return Optional.of(new Cliente(
                        rs.getString("id"),
                        rs.getString("cpf"),
                        status
                ));
            }
        } catch (SQLException e) {
            throw new RuntimeException("Erro ao consultar cliente no banco de dados", e);
        }
    }
}
