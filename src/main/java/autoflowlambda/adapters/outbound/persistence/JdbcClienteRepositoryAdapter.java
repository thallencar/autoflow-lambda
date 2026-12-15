package autoflowlambda.adapters.outbound.persistence;

import autoflowlambda.domain.enums.StatusCliente;
import autoflowlambda.domain.model.Cliente;
import autoflowlambda.ports.outbound.ClienteRepositoryPort;

import java.sql.*;
import java.util.Optional;
import java.util.Properties;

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
        String sql = "SELECT id_cliente, nr_documento, st_cliente "
                + "FROM tb_clientes WHERE nr_documento = ? LIMIT 1";

        Properties properties = new Properties();
        properties.setProperty("user", username);
        properties.setProperty("password", password);
        properties.setProperty("connectTimeout", "10");
        properties.setProperty("socketTimeout", "20");

        try (Connection conn = DriverManager.getConnection(jdbcUrl, properties);
             PreparedStatement stmt = conn.prepareStatement(sql)) {

            stmt.setString(1, cpfNormalizado);

            try (ResultSet rs = stmt.executeQuery()) {
                if (!rs.next()) {
                    return Optional.empty();
                }

                StatusCliente status = StatusCliente.fromString(rs.getString("st_cliente"));
                return Optional.of(new Cliente(
                        rs.getString("id_cliente"),
                        rs.getString("nr_documento"),
                        status
                ));
            }
        } catch (SQLException e) {
            throw new RuntimeException(
                    "Erro ao consultar cliente no banco de dados: " + e.getMessage(),
                    e
            );
        }
    }
}
