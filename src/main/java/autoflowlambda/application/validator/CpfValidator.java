package autoflowlambda.application.validator;

public class CpfValidator {

    public CpfValidator() {}

    public String normalizar(String cpf) {
        return cpf == null ? "" : cpf.replaceAll("\\D", "");
    }

    public boolean isValido(String cpfNormalizado) {
        if (cpfNormalizado == null || cpfNormalizado.length() != 11) {
            return false;
        }
        if (cpfNormalizado.chars().distinct().count() == 1) {
            return false;
        }

        return calcularDigito(cpfNormalizado, 9, 10) == Character.getNumericValue(cpfNormalizado.charAt(9))
                && calcularDigito(cpfNormalizado, 10, 11) == Character.getNumericValue(cpfNormalizado.charAt(10));
    }

    private int calcularDigito(String cpf, int tamanho, int pesoInicial) {
        int soma = 0;
        for (int i = 0; i < tamanho; i++) {
            int num = Character.getNumericValue(cpf.charAt(i));
            soma += num * (pesoInicial - i);
        }
        int resto = (soma * 10) % 11;
        return resto == 10 ? 0 : resto;
    }
}
