CREATE TABLE IF NOT EXISTS tb_clientes (
    id_cliente uuid NOT NULL PRIMARY KEY,
    dt_nascimento date NOT NULL,
    nr_documento varchar(255) NOT NULL,
    nm_email varchar(255) NOT NULL,
    tp_genero varchar(255) NOT NULL,
    nm_cliente varchar(255) NOT NULL,
    nr_telefone varchar(255) NOT NULL,
    id_endereco uuid NOT NULL,
    st_cliente varchar(20) NOT NULL DEFAULT 'ATIVO'
);

ALTER TABLE tb_clientes
    ADD COLUMN IF NOT EXISTS st_cliente varchar(20) NOT NULL DEFAULT 'ATIVO';

CREATE TABLE IF NOT EXISTS tb_enderecos (
    id_endereco uuid NOT NULL PRIMARY KEY,
    nm_bairro varchar(255) NOT NULL,
    nr_cep varchar(255) NOT NULL,
    nm_cidade varchar(255) NOT NULL,
    ds_complemento varchar(255) NULL,
    nm_logradouro varchar(255) NOT NULL,
    nr_numero integer NOT NULL,
    nm_uf varchar(255) NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_estoques (
    id_estoque uuid NOT NULL PRIMARY KEY,
    nm_item varchar(100) NOT NULL,
    nm_marca varchar(20) NOT NULL,
    qtd_estoque integer NOT NULL,
    qtd_minima integer NULL,
    tp_categoria varchar(20) NOT NULL,
    vl_unitario numeric NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_funcionarios (
    id_funcionario uuid NOT NULL PRIMARY KEY,
    ds_cargo varchar(255) NOT NULL,
    nr_cpf varchar(255) NOT NULL,
    dt_nascimento date NOT NULL,
    nm_email varchar(255) NOT NULL,
    tp_genero varchar(255) NOT NULL,
    nm_funcionario varchar(255) NOT NULL,
    nr_advertencias integer NULL,
    st_ocupado boolean NULL,
    nr_telefone varchar(255) NOT NULL,
    id_endereco uuid NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_orcamento_itens (
    id_orcamento_item uuid NOT NULL PRIMARY KEY,
    id_estoque uuid NULL,
    qt_item integer NOT NULL,
    st_reserva_estoque varchar(15) NOT NULL,
    vl_total numeric NOT NULL,
    vl_unitario numeric NOT NULL,
    id_orcamento uuid NOT NULL,
    id_orcamento_servico uuid NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_orcamento_servicos (
    id_orcamento_servico uuid NOT NULL PRIMARY KEY,
    vl_mao_de_obra numeric NOT NULL,
    id_orcamento uuid NULL,
    id_servico uuid NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_orcamentos (
    id_orcamento uuid NOT NULL PRIMARY KEY,
    dt_criacao timestamp without time zone NOT NULL,
    dt_decisao timestamp without time zone NULL,
    dt_expiracao timestamp without time zone NOT NULL,
    vl_mao_obra numeric NOT NULL,
    st_orcamento varchar(15) NOT NULL,
    vl_subtotal_pecas numeric NOT NULL,
    tp_orcamento varchar(20) NOT NULL,
    vl_total numeric NOT NULL,
    id_os uuid NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_ordens_servicos (
    id_os uuid NOT NULL PRIMARY KEY,
    dt_fim_execucao timestamp without time zone NULL,
    dt_inicio_execucao timestamp without time zone NULL,
    ds_diagnostico varchar(255) NULL,
    ds_motivo_cancelamento varchar(255) NULL,
    ds_relato_cliente varchar(255) NOT NULL,
    dt_abertura_os timestamp without time zone NOT NULL,
    dt_aceite_termo timestamp without time zone NULL,
    dt_aprovacao_orcamento timestamp without time zone NULL,
    dt_encerramento_os timestamp without time zone NULL,
    dt_fim_diagnostico timestamp without time zone NULL,
    dt_inicio_diagnostico timestamp without time zone NULL,
    dt_reagendamento_os timestamp without time zone NULL,
    id_cliente uuid NOT NULL,
    id_funcionario uuid NULL,
    id_veiculo uuid NOT NULL,
    nr_km_entrada integer NULL,
    st_pagamento varchar(15) NOT NULL,
    st_termo_aceito boolean NOT NULL,
    st_os varchar(30) NOT NULL,
    vl_taxa_permanencia numeric NULL
);

CREATE TABLE IF NOT EXISTS tb_os_servicos (
    id_os_servico uuid NOT NULL PRIMARY KEY,
    dt_fim_servico timestamp without time zone NULL,
    dt_inicio_servico timestamp without time zone NULL,
    id_os uuid NOT NULL,
    id_servico uuid NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_servicos (
    id_servico uuid NOT NULL PRIMARY KEY,
    ds_servico varchar(255) NOT NULL,
    qt_tempo_estimado_min integer NOT NULL,
    vl_servico numeric NOT NULL
);

CREATE TABLE IF NOT EXISTS tb_usuarios (
    id_usuario uuid NOT NULL PRIMARY KEY,
    nm_login varchar(255) NOT NULL,
    tp_perfil varchar(255) NOT NULL,
    nm_senha varchar(255) NOT NULL,
    id_cliente uuid NULL,
    id_funcionario uuid NULL
);

CREATE TABLE IF NOT EXISTS tb_veiculos (
    id_veiculo uuid NOT NULL PRIMARY KEY,
    nr_ano_fabricacao smallint NOT NULL,
    nm_cor varchar(255) NOT NULL,
    km_atual integer NULL,
    nm_marca varchar(255) NOT NULL,
    nm_modelo varchar(255) NOT NULL,
    nr_placa varchar(7) NOT NULL,
    id_cliente uuid NOT NULL
);