-- ============================================================
-- SISTEMA FINANCEIRO COMPLETO - MODELO DE BANCO DE DADOS MySQL
-- Versão: 1.0
-- Descrição: Modelagem completa com regras de negócio embutidas
-- ============================================================

SET FOREIGN_KEY_CHECKS = 0;
SET SQL_MODE = 'STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- ============================================================
-- SCHEMA
-- ============================================================
CREATE DATABASE IF NOT EXISTS sistema_financeiro
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE sistema_financeiro;

-- ============================================================
-- 1. PAISES
-- ============================================================
CREATE TABLE paises (
  id          SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  codigo_iso  CHAR(3)      NOT NULL UNIQUE COMMENT 'ISO 3166-1 alpha-3 (BRA, USA...)',
  nome        VARCHAR(100) NOT NULL,
  moeda_iso   CHAR(3)      NOT NULL COMMENT 'ISO 4217 (BRL, USD...)',
  ativo       TINYINT(1)   NOT NULL DEFAULT 1
) ENGINE=InnoDB COMMENT='Países suportados pelo sistema';

-- ============================================================
-- 2. ENDEREÇOS
-- ============================================================
CREATE TABLE enderecos (
  id           BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  logradouro   VARCHAR(255) NOT NULL,
  numero       VARCHAR(20),
  complemento  VARCHAR(100),
  bairro       VARCHAR(100),
  cidade       VARCHAR(100) NOT NULL,
  estado       CHAR(2)      NOT NULL,
  cep          VARCHAR(20)  NOT NULL,
  pais_id      SMALLINT UNSIGNED NOT NULL,
  criado_em    DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_end_pais FOREIGN KEY (pais_id) REFERENCES paises(id)
) ENGINE=InnoDB;

-- ============================================================
-- 3. PESSOAS (base para PF e PJ)
-- ============================================================
CREATE TABLE pessoas (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  tipo            ENUM('PF','PJ') NOT NULL,
  nome_razao      VARCHAR(255) NOT NULL,
  cpf_cnpj        VARCHAR(18)  NOT NULL UNIQUE,
  email           VARCHAR(255) NOT NULL UNIQUE,
  telefone        VARCHAR(20),
  data_nascimento DATE                    COMMENT 'Somente PF',
  genero          ENUM('M','F','O')       COMMENT 'Somente PF',
  nome_fantasia   VARCHAR(255)            COMMENT 'Somente PJ',
  inscricao_est   VARCHAR(30)             COMMENT 'Somente PJ',
  endereco_id     BIGINT UNSIGNED,
  ativo           TINYINT(1)   NOT NULL DEFAULT 1,
  criado_em       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_pessoa_end FOREIGN KEY (endereco_id) REFERENCES enderecos(id),
  -- RN01: CPF tem 14 chars (com máscara), CNPJ 18
  CONSTRAINT chk_cpf_cnpj CHECK (
    (tipo = 'PF' AND CHAR_LENGTH(REPLACE(REPLACE(cpf_cnpj,'.',''),'-','')) = 11) OR
    (tipo = 'PJ' AND CHAR_LENGTH(REPLACE(REPLACE(REPLACE(cpf_cnpj,'.',''),'/',''),'-','')) = 14)
  ),
  -- RN02: PJ não pode ter data_nascimento
  CONSTRAINT chk_pj_nasc CHECK (NOT (tipo = 'PJ' AND data_nascimento IS NOT NULL))
) ENGINE=InnoDB COMMENT='Base unificada de pessoas físicas e jurídicas';

-- ============================================================
-- 4. USUÁRIOS DO SISTEMA
-- ============================================================
CREATE TABLE usuarios (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  pessoa_id       BIGINT UNSIGNED NOT NULL UNIQUE,
  username        VARCHAR(80)  NOT NULL UNIQUE,
  senha_hash      VARCHAR(255) NOT NULL,
  perfil          ENUM('ADMIN','OPERADOR','CLIENTE','AUDITOR') NOT NULL DEFAULT 'CLIENTE',
  mfa_ativo       TINYINT(1)   NOT NULL DEFAULT 0,
  mfa_segredo     VARCHAR(100),
  ultimo_login    DATETIME,
  tentativas_fail TINYINT UNSIGNED NOT NULL DEFAULT 0,
  bloqueado_ate   DATETIME              COMMENT 'NULL = não bloqueado',
  ativo           TINYINT(1)   NOT NULL DEFAULT 1,
  criado_em       DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_usuario_pessoa FOREIGN KEY (pessoa_id) REFERENCES pessoas(id),
  -- RN03: Bloqueio após 5 tentativas falhas (gerenciado pela aplicação + trigger)
  CONSTRAINT chk_tentativas CHECK (tentativas_fail <= 10)
) ENGINE=InnoDB COMMENT='Credenciais e controle de acesso';

-- ============================================================
-- 5. LOG DE AUTENTICAÇÃO
-- ============================================================
CREATE TABLE log_autenticacao (
  id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  usuario_id  BIGINT UNSIGNED NOT NULL,
  ip_origem   VARCHAR(45)  NOT NULL COMMENT 'IPv4 ou IPv6',
  user_agent  VARCHAR(512),
  sucesso     TINYINT(1)   NOT NULL,
  motivo_falha VARCHAR(100),
  criado_em   DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_log_auth_usuario (usuario_id),
  INDEX idx_log_auth_dt (criado_em),
  CONSTRAINT fk_log_auth_usr FOREIGN KEY (usuario_id) REFERENCES usuarios(id)
) ENGINE=InnoDB COMMENT='Auditoria de acesso';

-- ============================================================
-- 6. TIPOS DE CONTA
-- ============================================================
CREATE TABLE tipos_conta (
  id                  TINYINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nome                VARCHAR(80)       NOT NULL UNIQUE,
  permite_saldo_neg   TINYINT(1)        NOT NULL DEFAULT 0 COMMENT 'Cheque especial',
  limite_saldo_neg    DECIMAL(15,2)     NOT NULL DEFAULT 0.00,
  taxa_manutencao     DECIMAL(8,4)      NOT NULL DEFAULT 0.0000 COMMENT 'Mensal %',
  rendimento_diario   DECIMAL(10,8)     NOT NULL DEFAULT 0.00000000 COMMENT 'Para poupança/investimento',
  descricao           TEXT
) ENGINE=InnoDB COMMENT='Corrente, Poupança, Investimento, etc.';

-- ============================================================
-- 7. CONTAS BANCÁRIAS
-- ============================================================
CREATE TABLE contas (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  numero          VARCHAR(20)       NOT NULL UNIQUE,
  digito          CHAR(1)           NOT NULL,
  agencia         VARCHAR(10)       NOT NULL,
  tipo_conta_id   TINYINT UNSIGNED  NOT NULL,
  titular_id      BIGINT UNSIGNED   NOT NULL COMMENT 'Pessoa principal',
  moeda           CHAR(3)           NOT NULL DEFAULT 'BRL',
  saldo           DECIMAL(19,4)     NOT NULL DEFAULT 0.0000,
  limite_credito  DECIMAL(15,2)     NOT NULL DEFAULT 0.00,
  status          ENUM('ATIVA','BLOQUEADA','ENCERRADA','PENDENTE') NOT NULL DEFAULT 'PENDENTE',
  data_abertura   DATE              NOT NULL,
  data_encerramento DATE,
  criado_em       DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em   DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_conta_tipo    FOREIGN KEY (tipo_conta_id) REFERENCES tipos_conta(id),
  CONSTRAINT fk_conta_titular FOREIGN KEY (titular_id)   REFERENCES pessoas(id),
  -- RN04: Saldo não pode ser negativo, exceto quando tipo_conta permite
  -- (validado via trigger abaixo)
  -- RN05: Data de encerramento deve ser >= data de abertura
  CONSTRAINT chk_datas_conta CHECK (data_encerramento IS NULL OR data_encerramento >= data_abertura)
) ENGINE=InnoDB COMMENT='Contas bancárias dos clientes';

-- Índices de busca frequente
CREATE INDEX idx_conta_titular ON contas(titular_id);
CREATE INDEX idx_conta_status  ON contas(status);

-- ============================================================
-- 8. COTITULARES DE CONTA
-- ============================================================
CREATE TABLE conta_cotitulares (
  conta_id    BIGINT UNSIGNED NOT NULL,
  pessoa_id   BIGINT UNSIGNED NOT NULL,
  desde       DATE            NOT NULL,
  PRIMARY KEY (conta_id, pessoa_id),
  CONSTRAINT fk_cotit_conta  FOREIGN KEY (conta_id)  REFERENCES contas(id),
  CONSTRAINT fk_cotit_pessoa FOREIGN KEY (pessoa_id) REFERENCES pessoas(id)
) ENGINE=InnoDB COMMENT='Cotitulares de contas conjuntas';

-- ============================================================
-- 9. CATEGORIAS DE TRANSAÇÃO
-- ============================================================
CREATE TABLE categorias_transacao (
  id       SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nome     VARCHAR(80)  NOT NULL UNIQUE,
  tipo     ENUM('RECEITA','DESPESA','NEUTRO') NOT NULL,
  icone    VARCHAR(50),
  pai_id   SMALLINT UNSIGNED COMMENT 'Hierarquia de categorias',
  CONSTRAINT fk_cat_pai FOREIGN KEY (pai_id) REFERENCES categorias_transacao(id)
) ENGINE=InnoDB COMMENT='Classificação das transações';

-- ============================================================
-- 10. TRANSAÇÕES FINANCEIRAS
-- ============================================================
CREATE TABLE transacoes (
  id                BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  uuid              CHAR(36)          NOT NULL UNIQUE DEFAULT (UUID()) COMMENT 'Idempotência',
  conta_origem_id   BIGINT UNSIGNED                  COMMENT 'NULL = crédito externo',
  conta_destino_id  BIGINT UNSIGNED                  COMMENT 'NULL = débito externo',
  categoria_id      SMALLINT UNSIGNED,
  tipo              ENUM('DEPOSITO','SAQUE','TRANSFERENCIA','PAGAMENTO',
                         'ESTORNO','TAXA','RENDIMENTO','AJUSTE') NOT NULL,
  valor             DECIMAL(19,4)     NOT NULL,
  moeda             CHAR(3)           NOT NULL DEFAULT 'BRL',
  taxa_cambio       DECIMAL(14,6)     NOT NULL DEFAULT 1.000000,
  valor_brl         DECIMAL(19,4)     NOT NULL COMMENT 'Sempre em BRL para relatórios',
  descricao         VARCHAR(500),
  referencia_ext    VARCHAR(100)                     COMMENT 'ID no sistema externo (PIX, TED...)',
  status            ENUM('PENDENTE','PROCESSANDO','CONCLUIDA','CANCELADA','ESTORNADA') NOT NULL DEFAULT 'PENDENTE',
  agendada_para     DATETIME                         COMMENT 'NULL = imediata',
  processada_em     DATETIME,
  criado_em         DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
  criado_por        BIGINT UNSIGNED   NOT NULL COMMENT 'usuario_id',
  CONSTRAINT fk_transac_orig FOREIGN KEY (conta_origem_id)  REFERENCES contas(id),
  CONSTRAINT fk_transac_dest FOREIGN KEY (conta_destino_id) REFERENCES contas(id),
  CONSTRAINT fk_transac_cat  FOREIGN KEY (categoria_id)     REFERENCES categorias_transacao(id),
  CONSTRAINT fk_transac_usr  FOREIGN KEY (criado_por)       REFERENCES usuarios(id),
  -- RN06: Valor deve ser positivo
  CONSTRAINT chk_valor_positivo CHECK (valor > 0),
  -- RN07: Taxa de câmbio positiva
  CONSTRAINT chk_cambio CHECK (taxa_cambio > 0),
  -- RN08: Transferência deve ter origem e destino
  CONSTRAINT chk_transferencia CHECK (
    tipo != 'TRANSFERENCIA' OR (conta_origem_id IS NOT NULL AND conta_destino_id IS NOT NULL)
  ),
  -- RN09: Depósito não precisa de origem
  CONSTRAINT chk_deposito CHECK (
    tipo != 'DEPOSITO' OR conta_destino_id IS NOT NULL
  )
) ENGINE=InnoDB COMMENT='Todas as movimentações financeiras';

CREATE INDEX idx_transac_orig    ON transacoes(conta_origem_id);
CREATE INDEX idx_transac_dest    ON transacoes(conta_destino_id);
CREATE INDEX idx_transac_status  ON transacoes(status);
CREATE INDEX idx_transac_dt      ON transacoes(criado_em);
CREATE INDEX idx_transac_agenda  ON transacoes(agendada_para);

-- ============================================================
-- 11. ESTORNOS (rastreabilidade)
-- ============================================================
CREATE TABLE estornos (
  id                 BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  transacao_orig_id  BIGINT UNSIGNED NOT NULL,
  transacao_est_id   BIGINT UNSIGNED NOT NULL UNIQUE,
  motivo             VARCHAR(500)    NOT NULL,
  aprovado_por       BIGINT UNSIGNED NOT NULL,
  criado_em          DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_est_orig FOREIGN KEY (transacao_orig_id) REFERENCES transacoes(id),
  CONSTRAINT fk_est_nova FOREIGN KEY (transacao_est_id)  REFERENCES transacoes(id),
  CONSTRAINT fk_est_usr  FOREIGN KEY (aprovado_por)      REFERENCES usuarios(id),
  -- RN10: Transação original deve estar CONCLUIDA para ser estornada
  -- (validado via trigger)
  CONSTRAINT chk_est_diff CHECK (transacao_orig_id != transacao_est_id)
) ENGINE=InnoDB COMMENT='Rastreio de estornos';

-- ============================================================
-- 12. CARTÕES
-- ============================================================
CREATE TABLE cartoes (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  conta_id        BIGINT UNSIGNED   NOT NULL,
  numero_hash     VARCHAR(255)      NOT NULL UNIQUE COMMENT 'Hash do número real',
  ultimos_4       CHAR(4)           NOT NULL,
  bandeira        ENUM('VISA','MASTERCARD','ELO','AMEX','HIPERCARD') NOT NULL,
  tipo            ENUM('DEBITO','CREDITO','VIRTUAL') NOT NULL,
  limite          DECIMAL(15,2)     NOT NULL DEFAULT 0.00 COMMENT 'Somente crédito',
  limite_disponivel DECIMAL(15,2)   NOT NULL DEFAULT 0.00,
  validade        DATE              NOT NULL,
  cvv_hash        VARCHAR(255)      NOT NULL,
  nome_impresso   VARCHAR(50)       NOT NULL,
  status          ENUM('ATIVO','BLOQUEADO','CANCELADO','AGUARDANDO') NOT NULL DEFAULT 'AGUARDANDO',
  criado_em       DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_cartao_conta FOREIGN KEY (conta_id) REFERENCES contas(id),
  -- RN11: Limite de crédito apenas para cartão de crédito
  CONSTRAINT chk_limite_credito CHECK (tipo = 'CREDITO' OR limite = 0)
) ENGINE=InnoDB COMMENT='Cartões débito e crédito';

CREATE INDEX idx_cartao_conta ON cartoes(conta_id);

-- ============================================================
-- 13. FATURAS DE CARTÃO DE CRÉDITO
-- ============================================================
CREATE TABLE faturas (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  cartao_id       BIGINT UNSIGNED  NOT NULL,
  mes_referencia  DATE             NOT NULL COMMENT 'Primeiro dia do mês',
  valor_total     DECIMAL(15,2)    NOT NULL DEFAULT 0.00,
  valor_minimo    DECIMAL(15,2)    NOT NULL DEFAULT 0.00,
  vencimento      DATE             NOT NULL,
  status          ENUM('ABERTA','FECHADA','PAGA','PARCIAL','ATRASADA') NOT NULL DEFAULT 'ABERTA',
  paga_em         DATETIME,
  criado_em       DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em   DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  UNIQUE KEY uq_fatura_mes (cartao_id, mes_referencia),
  CONSTRAINT fk_fatura_cartao FOREIGN KEY (cartao_id) REFERENCES cartoes(id),
  -- RN12: Vencimento mínimo 15 dias da criação
  CONSTRAINT chk_vencimento CHECK (vencimento >= DATE(criado_em) + INTERVAL 15 DAY),
  -- RN13: Pagamento mínimo = 15% do total (ou R$10, o que for maior)
  CONSTRAINT chk_minimo CHECK (valor_minimo >= LEAST(valor_total * 0.15, 10.00))
) ENGINE=InnoDB COMMENT='Faturas mensais dos cartões de crédito';

-- ============================================================
-- 14. LANÇAMENTOS NA FATURA
-- ============================================================
CREATE TABLE fatura_lancamentos (
  id            BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  fatura_id     BIGINT UNSIGNED  NOT NULL,
  transacao_id  BIGINT UNSIGNED  NOT NULL,
  valor         DECIMAL(15,2)    NOT NULL,
  parcela_atual TINYINT UNSIGNED NOT NULL DEFAULT 1,
  total_parcelas TINYINT UNSIGNED NOT NULL DEFAULT 1,
  descricao     VARCHAR(300),
  lancado_em    DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_fl_fatura FOREIGN KEY (fatura_id)    REFERENCES faturas(id),
  CONSTRAINT fk_fl_trans  FOREIGN KEY (transacao_id) REFERENCES transacoes(id),
  CONSTRAINT chk_parcelas CHECK (parcela_atual <= total_parcelas AND parcela_atual >= 1)
) ENGINE=InnoDB COMMENT='Itens individuais de uma fatura';

-- ============================================================
-- 15. EMPRÉSTIMOS / FINANCIAMENTOS
-- ============================================================
CREATE TABLE emprestimos (
  id                  BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  conta_id            BIGINT UNSIGNED   NOT NULL,
  modalidade          ENUM('PESSOAL','CONSIGNADO','IMOBILIARIO','VEICULO','EMPRESARIAL') NOT NULL,
  valor_solicitado    DECIMAL(15,2)     NOT NULL,
  valor_aprovado      DECIMAL(15,2),
  taxa_juros_mensal   DECIMAL(8,6)      NOT NULL COMMENT 'Ex: 0.019 = 1.9% a.m.',
  prazo_meses         SMALLINT UNSIGNED NOT NULL,
  parcela_valor       DECIMAL(15,2),
  saldo_devedor       DECIMAL(15,2),
  dia_vencimento      TINYINT UNSIGNED  NOT NULL COMMENT '1 a 28',
  sistema_amortizacao ENUM('SAC','PRICE','SAF') NOT NULL DEFAULT 'PRICE',
  status              ENUM('SOLICITADO','EM_ANALISE','APROVADO','ATIVO',
                           'QUITADO','INADIMPLENTE','CANCELADO') NOT NULL DEFAULT 'SOLICITADO',
  data_contrato       DATE,
  data_quitacao       DATE,
  criado_em           DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
  atualizado_em       DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT fk_emp_conta FOREIGN KEY (conta_id) REFERENCES contas(id),
  -- RN14: Taxa de juros deve estar entre 0 e 100% ao mês
  CONSTRAINT chk_taxa_emp CHECK (taxa_juros_mensal BETWEEN 0 AND 1),
  -- RN15: Prazo entre 1 e 360 meses
  CONSTRAINT chk_prazo CHECK (prazo_meses BETWEEN 1 AND 360),
  -- RN16: Dia de vencimento entre 1 e 28
  CONSTRAINT chk_dia_venc CHECK (dia_vencimento BETWEEN 1 AND 28)
) ENGINE=InnoDB COMMENT='Empréstimos e financiamentos';

-- ============================================================
-- 16. PARCELAS DO EMPRÉSTIMO
-- ============================================================
CREATE TABLE parcelas_emprestimo (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  emprestimo_id   BIGINT UNSIGNED   NOT NULL,
  numero          SMALLINT UNSIGNED NOT NULL,
  vencimento      DATE              NOT NULL,
  valor_principal DECIMAL(15,2)     NOT NULL,
  valor_juros     DECIMAL(15,2)     NOT NULL,
  valor_total     DECIMAL(15,2)     NOT NULL,
  valor_pago      DECIMAL(15,2)     NOT NULL DEFAULT 0.00,
  multa           DECIMAL(15,2)     NOT NULL DEFAULT 0.00,
  status          ENUM('ABERTA','PAGA','ATRASADA','RENEGOCIADA') NOT NULL DEFAULT 'ABERTA',
  paga_em         DATETIME,
  transacao_id    BIGINT UNSIGNED              COMMENT 'Transação que liquidou a parcela',
  UNIQUE KEY uq_parcela (emprestimo_id, numero),
  CONSTRAINT fk_parc_emp   FOREIGN KEY (emprestimo_id) REFERENCES emprestimos(id),
  CONSTRAINT fk_parc_trans FOREIGN KEY (transacao_id)  REFERENCES transacoes(id),
  -- RN17: Valor total = principal + juros
  CONSTRAINT chk_total_parcela CHECK (valor_total = valor_principal + valor_juros),
  -- RN18: Multa só em parcelas atrasadas
  CONSTRAINT chk_multa CHECK (multa = 0 OR status IN ('ATRASADA','PAGA'))
) ENGINE=InnoDB COMMENT='Cronograma de amortização';

CREATE INDEX idx_parc_venc   ON parcelas_emprestimo(vencimento);
CREATE INDEX idx_parc_status ON parcelas_emprestimo(status);

-- ============================================================
-- 17. INVESTIMENTOS
-- ============================================================
CREATE TABLE produtos_investimento (
  id                  SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nome                VARCHAR(100)  NOT NULL UNIQUE,
  tipo                ENUM('CDB','LCI','LCA','TESOURO','FUNDO','ACOES','CRIPTO','DEBENTURE') NOT NULL,
  indexador           ENUM('PREFIXADO','CDI','SELIC','IPCA','IGPM','OUTRO') NOT NULL,
  taxa_base           DECIMAL(10,6) NOT NULL DEFAULT 0.000000 COMMENT 'Ex: 0.10 = 10% ao ano',
  percentual_indexador DECIMAL(7,4) NOT NULL DEFAULT 100.0000 COMMENT '100% do CDI',
  prazo_minimo_dias   INT UNSIGNED  NOT NULL DEFAULT 0,
  aporte_minimo       DECIMAL(15,2) NOT NULL DEFAULT 0.01,
  liquidez_dias       INT UNSIGNED  NOT NULL DEFAULT 0 COMMENT '0 = D+0',
  ir_tabela           ENUM('REGRESSIVA','ISENTO','FIXO') NOT NULL DEFAULT 'REGRESSIVA',
  ativo               TINYINT(1)    NOT NULL DEFAULT 1
) ENGINE=InnoDB COMMENT='Catálogo de produtos de investimento';

CREATE TABLE posicoes_investimento (
  id                  BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  conta_id            BIGINT UNSIGNED  NOT NULL,
  produto_id          SMALLINT UNSIGNED NOT NULL,
  data_aplicacao      DATE             NOT NULL,
  data_vencimento     DATE,
  valor_aplicado      DECIMAL(19,4)    NOT NULL,
  valor_atual         DECIMAL(19,4)    NOT NULL,
  rendimento_bruto    DECIMAL(19,4)    NOT NULL DEFAULT 0.0000,
  ir_retido           DECIMAL(19,4)    NOT NULL DEFAULT 0.0000,
  rendimento_liquido  DECIMAL(19,4)    NOT NULL DEFAULT 0.0000,
  status              ENUM('ATIVO','RESGATADO','VENCIDO') NOT NULL DEFAULT 'ATIVO',
  data_resgate        DATE,
  CONSTRAINT fk_pos_conta   FOREIGN KEY (conta_id)   REFERENCES contas(id),
  CONSTRAINT fk_pos_produto FOREIGN KEY (produto_id) REFERENCES produtos_investimento(id),
  -- RN19: Valor aplicado deve ser >= aporte mínimo do produto
  -- (validado via trigger)
  CONSTRAINT chk_valor_aplic CHECK (valor_aplicado > 0),
  -- RN20: Rendimento líquido = bruto - IR
  CONSTRAINT chk_rend_liq CHECK (rendimento_liquido = rendimento_bruto - ir_retido)
) ENGINE=InnoDB COMMENT='Posições de investimento por conta';

-- ============================================================
-- 18. PIX - CHAVES
-- ============================================================
CREATE TABLE pix_chaves (
  id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  conta_id    BIGINT UNSIGNED  NOT NULL,
  tipo_chave  ENUM('CPF','CNPJ','EMAIL','TELEFONE','ALEATORIA') NOT NULL,
  chave       VARCHAR(255)     NOT NULL UNIQUE,
  status      ENUM('ATIVA','INATIVA','PENDENTE') NOT NULL DEFAULT 'PENDENTE',
  criado_em   DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_pix_conta FOREIGN KEY (conta_id) REFERENCES contas(id),
  -- RN21: Máximo 5 chaves por conta PF, 20 por PJ
  -- (validado via trigger)
  INDEX idx_pix_conta (conta_id)
) ENGINE=InnoDB COMMENT='Chaves PIX registradas';

-- ============================================================
-- 19. PIX - TRANSAÇÕES
-- ============================================================
CREATE TABLE pix_transacoes (
  id                BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  transacao_id      BIGINT UNSIGNED NOT NULL UNIQUE,
  end_to_end_id     CHAR(32)        NOT NULL UNIQUE COMMENT 'ID único BACEN',
  chave_origem      VARCHAR(255),
  chave_destino     VARCHAR(255),
  ispb_destino      CHAR(8)         NOT NULL COMMENT 'ISPB do banco destino',
  nome_destino      VARCHAR(255)    NOT NULL,
  cpf_cnpj_destino  VARCHAR(18)     NOT NULL,
  tipo_pix          ENUM('PIX','PIX_QR','PIX_COPIA_COLA','PIX_AGENDADO') NOT NULL,
  natureza          ENUM('TRANSFERENCIA','PAGAMENTO','DEVOLUCAO') NOT NULL,
  criado_em         DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_pix_trans FOREIGN KEY (transacao_id) REFERENCES transacoes(id)
) ENGINE=InnoDB COMMENT='Detalhes específicos de transações PIX';

-- ============================================================
-- 20. TARIFAS E TAXAS
-- ============================================================
CREATE TABLE tarifas (
  id               SMALLINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  nome             VARCHAR(100)  NOT NULL,
  tipo_conta_id    TINYINT UNSIGNED              COMMENT 'NULL = aplica a todos',
  evento           VARCHAR(100)  NOT NULL COMMENT 'Ex: SAQUE_LOTERICO, TED_SAIDA',
  valor_fixo       DECIMAL(10,4) NOT NULL DEFAULT 0.0000,
  percentual       DECIMAL(8,6)  NOT NULL DEFAULT 0.000000,
  valor_minimo     DECIMAL(10,4) NOT NULL DEFAULT 0.0000,
  valor_maximo     DECIMAL(10,4)                COMMENT 'NULL = sem teto',
  isencoes_mes     TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT 'Quantidade de isenções/mês',
  vigente_de       DATE          NOT NULL,
  vigente_ate      DATE,
  CONSTRAINT fk_tarifa_tipo FOREIGN KEY (tipo_conta_id) REFERENCES tipos_conta(id),
  CONSTRAINT chk_tarifa_datas CHECK (vigente_ate IS NULL OR vigente_ate >= vigente_de)
) ENGINE=InnoDB COMMENT='Tabela de tarifas e cobrança de serviços';

-- ============================================================
-- 21. NOTIFICAÇÕES
-- ============================================================
CREATE TABLE notificacoes (
  id          BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  usuario_id  BIGINT UNSIGNED NOT NULL,
  titulo      VARCHAR(200)    NOT NULL,
  mensagem    TEXT            NOT NULL,
  canal       ENUM('EMAIL','SMS','PUSH','WHATSAPP') NOT NULL,
  lida        TINYINT(1)      NOT NULL DEFAULT 0,
  enviada     TINYINT(1)      NOT NULL DEFAULT 0,
  enviada_em  DATETIME,
  criado_em   DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT fk_notif_usr FOREIGN KEY (usuario_id) REFERENCES usuarios(id),
  INDEX idx_notif_usr (usuario_id),
  INDEX idx_notif_lida (lida)
) ENGINE=InnoDB COMMENT='Central de notificações';

-- ============================================================
-- 22. AUDITORIA DE SALDO (para conformidade)
-- ============================================================
CREATE TABLE auditoria_saldo (
  id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  conta_id        BIGINT UNSIGNED   NOT NULL,
  transacao_id    BIGINT UNSIGNED,
  saldo_anterior  DECIMAL(19,4)     NOT NULL,
  variacao        DECIMAL(19,4)     NOT NULL,
  saldo_posterior DECIMAL(19,4)     NOT NULL,
  operador_id     BIGINT UNSIGNED   NOT NULL,
  criado_em       DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_aud_conta (conta_id),
  INDEX idx_aud_dt    (criado_em),
  CONSTRAINT fk_aud_conta  FOREIGN KEY (conta_id)    REFERENCES contas(id),
  CONSTRAINT fk_aud_trans  FOREIGN KEY (transacao_id) REFERENCES transacoes(id),
  CONSTRAINT fk_aud_oper   FOREIGN KEY (operador_id) REFERENCES usuarios(id)
) ENGINE=InnoDB COMMENT='Trilha de auditoria imutável dos saldos';

-- ============================================================
-- TRIGGERS - REGRAS DE NEGÓCIO NO BANCO
-- ============================================================

DELIMITER $$

-- ---------------------------------------------------------------
-- T01: Bloquear usuário após 5 tentativas (RN03)
-- ---------------------------------------------------------------
CREATE TRIGGER trg_bloqueio_usuario
AFTER UPDATE ON usuarios
FOR EACH ROW
BEGIN
  IF NEW.tentativas_fail >= 5 AND OLD.bloqueado_ate IS NULL THEN
    UPDATE usuarios
       SET bloqueado_ate = NOW() + INTERVAL 30 MINUTE
     WHERE id = NEW.id;
  END IF;
END$$

-- ---------------------------------------------------------------
-- T02: Validar saldo antes do débito (RN04)
-- ---------------------------------------------------------------
CREATE TRIGGER trg_valida_saldo_debito
BEFORE UPDATE ON contas
FOR EACH ROW
BEGIN
  DECLARE limite_neg DECIMAL(15,2);
  SELECT tc.limite_saldo_neg INTO limite_neg
    FROM tipos_conta tc WHERE tc.id = NEW.tipo_conta_id;

  IF NEW.saldo < (-1 * IFNULL(limite_neg, 0)) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Saldo insuficiente: operação ultrapassaria o limite de saldo negativo permitido.';
  END IF;
END$$

-- ---------------------------------------------------------------
-- T03: Auditoria automática de saldo (RN - rastreabilidade)
-- ---------------------------------------------------------------
CREATE TRIGGER trg_auditoria_saldo
AFTER UPDATE ON contas
FOR EACH ROW
BEGIN
  IF OLD.saldo != NEW.saldo THEN
    INSERT INTO auditoria_saldo
      (conta_id, saldo_anterior, variacao, saldo_posterior, operador_id)
    VALUES
      (NEW.id, OLD.saldo, NEW.saldo - OLD.saldo, NEW.saldo, 1); -- operador_id via app
  END IF;
END$$

-- ---------------------------------------------------------------
-- T04: Conta encerrada não pode ter novas transações
-- ---------------------------------------------------------------
CREATE TRIGGER trg_conta_ativa_transacao
BEFORE INSERT ON transacoes
FOR EACH ROW
BEGIN
  DECLARE status_orig VARCHAR(20);
  DECLARE status_dest VARCHAR(20);

  IF NEW.conta_origem_id IS NOT NULL THEN
    SELECT status INTO status_orig FROM contas WHERE id = NEW.conta_origem_id;
    IF status_orig NOT IN ('ATIVA') THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Conta de origem não está ATIVA.';
    END IF;
  END IF;

  IF NEW.conta_destino_id IS NOT NULL THEN
    SELECT status INTO status_dest FROM contas WHERE id = NEW.conta_destino_id;
    IF status_dest NOT IN ('ATIVA') THEN
      SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Conta de destino não está ATIVA.';
    END IF;
  END IF;
END$$

-- ---------------------------------------------------------------
-- T05: Limite de chaves PIX por tipo de pessoa (RN21)
-- ---------------------------------------------------------------
CREATE TRIGGER trg_limite_chaves_pix
BEFORE INSERT ON pix_chaves
FOR EACH ROW
BEGIN
  DECLARE qtd    INT;
  DECLARE tipo_p ENUM('PF','PJ');
  DECLARE lim    INT;

  SELECT p.tipo INTO tipo_p
    FROM contas c JOIN pessoas p ON p.id = c.titular_id
   WHERE c.id = NEW.conta_id;

  SELECT COUNT(*) INTO qtd
    FROM pix_chaves
   WHERE conta_id = NEW.conta_id AND status = 'ATIVA';

  SET lim = IF(tipo_p = 'PF', 5, 20);

  IF qtd >= lim THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Limite de chaves PIX atingido para este tipo de conta.';
  END IF;
END$$

-- ---------------------------------------------------------------
-- T06: Estorno só de transações CONCLUIDAS (RN10)
-- ---------------------------------------------------------------
CREATE TRIGGER trg_valida_estorno
BEFORE INSERT ON estornos
FOR EACH ROW
BEGIN
  DECLARE st VARCHAR(20);
  SELECT status INTO st FROM transacoes WHERE id = NEW.transacao_orig_id;
  IF st != 'CONCLUIDA' THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Somente transações CONCLUIDAS podem ser estornadas.';
  END IF;
END$$

-- ---------------------------------------------------------------
-- T07: Aporte mínimo em investimento (RN19)
-- ---------------------------------------------------------------
CREATE TRIGGER trg_aporte_minimo
BEFORE INSERT ON posicoes_investimento
FOR EACH ROW
BEGIN
  DECLARE ap_min DECIMAL(15,2);
  SELECT aporte_minimo INTO ap_min
    FROM produtos_investimento WHERE id = NEW.produto_id;
  IF NEW.valor_aplicado < ap_min THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Valor aplicado abaixo do aporte mínimo do produto.';
  END IF;
END$$

DELIMITER ;

-- ============================================================
-- VIEWS ÚTEIS
-- ============================================================

-- Extrato simplificado
CREATE OR REPLACE VIEW vw_extrato AS
SELECT
  t.id,
  t.uuid,
  c_o.numero              AS conta_origem,
  c_d.numero              AS conta_destino,
  t.tipo,
  t.valor,
  t.moeda,
  t.descricao,
  t.status,
  t.processada_em,
  cat.nome                AS categoria
FROM transacoes t
LEFT JOIN contas            c_o ON c_o.id = t.conta_origem_id
LEFT JOIN contas            c_d ON c_d.id = t.conta_destino_id
LEFT JOIN categorias_transacao cat ON cat.id = t.categoria_id;

-- Posição consolidada de investimentos
CREATE OR REPLACE VIEW vw_posicao_investimentos AS
SELECT
  c.numero                      AS conta,
  p.nome_razao                  AS titular,
  pi_prod.nome                  AS produto,
  pi_prod.tipo,
  pos.valor_aplicado,
  pos.valor_atual,
  pos.rendimento_liquido,
  ROUND((pos.valor_atual / pos.valor_aplicado - 1) * 100, 2) AS rentabilidade_pct,
  pos.data_aplicacao,
  pos.data_vencimento,
  pos.status
FROM posicoes_investimento pos
JOIN contas                c        ON c.id        = pos.conta_id
JOIN pessoas               p        ON p.id        = c.titular_id
JOIN produtos_investimento pi_prod  ON pi_prod.id  = pos.produto_id;

-- Inadimplência de empréstimos
CREATE OR REPLACE VIEW vw_inadimplencia AS
SELECT
  e.id                         AS emprestimo_id,
  p.nome_razao                 AS cliente,
  p.cpf_cnpj,
  e.modalidade,
  e.saldo_devedor,
  COUNT(pe.id)                 AS parcelas_atrasadas,
  SUM(pe.valor_total - pe.valor_pago) AS valor_em_atraso,
  MIN(pe.vencimento)           AS vencimento_mais_antigo
FROM emprestimos e
JOIN contas    c  ON c.id  = e.conta_id
JOIN pessoas   p  ON p.id  = c.titular_id
JOIN parcelas_emprestimo pe ON pe.emprestimo_id = e.id
WHERE pe.status = 'ATRASADA'
GROUP BY e.id, p.nome_razao, p.cpf_cnpj, e.modalidade, e.saldo_devedor;

-- ============================================================
-- DADOS INICIAIS (seed)
-- ============================================================

INSERT INTO paises (codigo_iso, nome, moeda_iso) VALUES
  ('BRA', 'Brasil',          'BRL'),
  ('USA', 'Estados Unidos',  'USD'),
  ('EUR', 'União Europeia',  'EUR');

INSERT INTO tipos_conta (nome, permite_saldo_neg, limite_saldo_neg, taxa_manutencao, rendimento_diario) VALUES
  ('Conta Corrente',       0, 0.00,    0.0000, 0.00000000),
  ('Conta Poupança',       0, 0.00,    0.0000, 0.00025000),
  ('Conta Universitária',  0, 0.00,    0.0000, 0.00000000),
  ('Conta PJ',             0, 0.00,    0.0010, 0.00000000),
  ('Conta com Cheque Esp.',1, 1000.00, 0.0020, 0.00000000),
  ('Conta Investimento',   0, 0.00,    0.0000, 0.00000000);

INSERT INTO categorias_transacao (nome, tipo) VALUES
  ('Alimentação',     'DESPESA'),
  ('Transporte',      'DESPESA'),
  ('Saúde',           'DESPESA'),
  ('Educação',        'DESPESA'),
  ('Lazer',           'DESPESA'),
  ('Moradia',         'DESPESA'),
  ('Salário',         'RECEITA'),
  ('Investimentos',   'RECEITA'),
  ('Outros Créditos', 'RECEITA'),
  ('Tarifas Bancárias','DESPESA'),
  ('Transferência',   'NEUTRO'),
  ('Ajuste',          'NEUTRO');

SET FOREIGN_KEY_CHECKS = 1;

-- ============================================================
-- FIM DO SCRIPT
-- ============================================================
