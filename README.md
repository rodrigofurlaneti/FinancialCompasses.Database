# 📊 Sistema Financeiro — Documentação do Banco de Dados

> **Versão:** 1.0 | **Engine:** MySQL 8.0+ | **Charset:** utf8mb4_unicode_ci

---

## Sumário

1. [Visão Geral](#visão-geral)
2. [Diagrama MER](#diagrama-mer)
3. [Módulos do Sistema](#módulos-do-sistema)
4. [Dicionário de Tabelas](#dicionário-de-tabelas)
5. [Relacionamentos](#relacionamentos)
6. [Regras de Negócio](#regras-de-negócio)
7. [Triggers](#triggers)
8. [Views](#views)
9. [Dados Iniciais (Seed)](#dados-iniciais-seed)
10. [Guia de Integração](#guia-de-integração)

---

## Visão Geral

O banco de dados `sistema_financeiro` modela um sistema bancário completo, cobrindo cadastro de clientes, contas, movimentações, cartões, crédito, investimentos e PIX. Todas as principais regras de negócio estão embutidas via `CHECK constraints` e `TRIGGERS`, garantindo integridade mesmo em acessos diretos ao banco.

### Estatísticas do Modelo

| Item | Quantidade |
|---|---|
| Tabelas | 22 |
| Triggers | 7 |
| Views | 3 |
| Regras de Negócio (RNs) | 21 |
| Módulos | 8 |

---

## Diagrama MER

```
┌─────────────┐        ┌──────────────┐        ┌────────────────┐
│   paises    │◄───────│  enderecos   │◄───────│    pessoas     │
└─────────────┘        └──────────────┘        └───────┬────────┘
                                                        │ 1
                                               ┌────────▼────────┐
                                               │    usuarios     │
                                               └────────┬────────┘
                                                        │
                                               ┌────────▼────────┐
                                               │log_autenticacao │
                                               └─────────────────┘

┌─────────────┐        ┌──────────────┐        ┌────────────────┐
│ tipos_conta │◄───────│    contas    │────────►│    pessoas     │
└─────────────┘        └──────┬───────┘        └────────────────┘
                               │
          ┌────────────────────┼────────────────────────┐
          │                    │                        │
   ┌──────▼──────┐    ┌────────▼────────┐    ┌─────────▼───────┐
   │  cartoes    │    │   transacoes    │    │   emprestimos   │
   └──────┬──────┘    └────────┬────────┘    └────────┬────────┘
          │                    │                       │
   ┌──────▼──────┐    ┌────────▼────────┐    ┌────────▼────────┐
   │   faturas   │    │    estornos     │    │parc_emprestimo  │
   └──────┬──────┘    └─────────────────┘    └─────────────────┘
          │
   ┌──────▼──────────┐
   │fatura_lancamentos│
   └──────────────────┘

┌──────────────────────┐        ┌───────────────────┐
│ produtos_investimento│◄───────│posicoes_invest.   │
└──────────────────────┘        └───────────────────┘

┌──────────────┐        ┌──────────────────┐
│  pix_chaves  │        │  pix_transacoes  │
└──────────────┘        └──────────────────┘

┌──────────────┐        ┌──────────────────┐        ┌──────────────┐
│   tarifas    │        │  notificacoes    │        │audit_saldo   │
└──────────────┘        └──────────────────┘        └──────────────┘
```

---

## Módulos do Sistema

| Módulo | Tabelas | Responsabilidade |
|---|---|---|
| **Cadastro** | `paises`, `enderecos`, `pessoas`, `usuarios`, `log_autenticacao` | Identidade e acesso de clientes |
| **Contas** | `tipos_conta`, `contas`, `conta_cotitulares` | Abertura e gestão de contas bancárias |
| **Transações** | `transacoes`, `categorias_transacao`, `estornos` | Movimentações financeiras |
| **Cartões** | `cartoes`, `faturas`, `fatura_lancamentos` | Débito, crédito e faturamento |
| **Crédito** | `emprestimos`, `parcelas_emprestimo` | Empréstimos e financiamentos |
| **Investimentos** | `produtos_investimento`, `posicoes_investimento` | Aplicações financeiras |
| **PIX** | `pix_chaves`, `pix_transacoes` | Pagamentos instantâneos |
| **Operacional** | `tarifas`, `notificacoes`, `auditoria_saldo` | Tarifas, alertas e conformidade |

---

## Dicionário de Tabelas

---

### 🌍 `paises`

Armazena os países suportados pelo sistema, servindo de referência para endereços e moedas.

| Coluna | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `id` | SMALLINT UNSIGNED | ✅ PK | Identificador único |
| `codigo_iso` | CHAR(3) | ✅ UNIQUE | Código ISO 3166-1 alpha-3 (ex: `BRA`, `USA`) |
| `nome` | VARCHAR(100) | ✅ | Nome do país |
| `moeda_iso` | CHAR(3) | ✅ | Código da moeda ISO 4217 (ex: `BRL`, `USD`) |
| `ativo` | TINYINT(1) | ✅ | Flag de ativação |

**Relacionamentos:** referenciado por `enderecos.pais_id`

---

### 🏠 `enderecos`

Centraliza endereços utilizados por pessoas físicas e jurídicas, evitando duplicação.

| Coluna | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | ✅ PK | Identificador único |
| `logradouro` | VARCHAR(255) | ✅ | Rua, avenida, etc. |
| `numero` | VARCHAR(20) | ❌ | Número do imóvel |
| `complemento` | VARCHAR(100) | ❌ | Apto, sala, bloco |
| `bairro` | VARCHAR(100) | ❌ | Bairro |
| `cidade` | VARCHAR(100) | ✅ | Cidade |
| `estado` | CHAR(2) | ✅ | UF (ex: SP, RJ) |
| `cep` | VARCHAR(20) | ✅ | CEP ou código postal |
| `pais_id` | SMALLINT UNSIGNED | ✅ FK | Referência a `paises` |
| `criado_em` | DATETIME | ✅ | Data de criação (auto) |

---

### 👤 `pessoas`

Tabela base unificada para clientes Pessoa Física (PF) e Pessoa Jurídica (PJ). O campo `tipo` direciona a validação dos demais campos.

| Coluna | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | ✅ PK | Identificador único |
| `tipo` | ENUM('PF','PJ') | ✅ | Tipo da pessoa |
| `nome_razao` | VARCHAR(255) | ✅ | Nome completo ou razão social |
| `cpf_cnpj` | VARCHAR(18) | ✅ UNIQUE | CPF (11 dígitos) ou CNPJ (14 dígitos) |
| `email` | VARCHAR(255) | ✅ UNIQUE | E-mail de contato |
| `telefone` | VARCHAR(20) | ❌ | Telefone com DDD |
| `data_nascimento` | DATE | ❌ | Apenas PF |
| `genero` | ENUM('M','F','O') | ❌ | Apenas PF |
| `nome_fantasia` | VARCHAR(255) | ❌ | Apenas PJ |
| `inscricao_est` | VARCHAR(30) | ❌ | Inscrição Estadual (PJ) |
| `endereco_id` | BIGINT UNSIGNED | ❌ FK | Referência a `enderecos` |
| `ativo` | TINYINT(1) | ✅ | Flag de ativação |

**Constraints:**
- `chk_cpf_cnpj` — CPF com 11 dígitos ou CNPJ com 14 dígitos
- `chk_pj_nasc` — PJ não pode ter `data_nascimento`

---

### 🔐 `usuarios`

Credenciais e controle de acesso ao sistema. Cada usuário é vinculado a exatamente uma pessoa.

| Coluna | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | ✅ PK | Identificador único |
| `pessoa_id` | BIGINT UNSIGNED | ✅ FK UNIQUE | Referência a `pessoas` |
| `username` | VARCHAR(80) | ✅ UNIQUE | Login do usuário |
| `senha_hash` | VARCHAR(255) | ✅ | Hash da senha (bcrypt/argon2) |
| `perfil` | ENUM | ✅ | `ADMIN`, `OPERADOR`, `CLIENTE`, `AUDITOR` |
| `mfa_ativo` | TINYINT(1) | ✅ | Autenticação multifator habilitada |
| `mfa_segredo` | VARCHAR(100) | ❌ | Segredo TOTP (HOTP/TOTP) |
| `ultimo_login` | DATETIME | ❌ | Timestamp do último acesso |
| `tentativas_fail` | TINYINT UNSIGNED | ✅ | Contador de falhas consecutivas |
| `bloqueado_ate` | DATETIME | ❌ | Bloqueio temporário (NULL = ativo) |
| `ativo` | TINYINT(1) | ✅ | Flag de ativação |

> ⚠️ **RN03:** Após 5 tentativas falhas, o trigger `trg_bloqueio_usuario` seta `bloqueado_ate = NOW() + 30 min`.

---

### 📋 `log_autenticacao`

Registro imutável de todas as tentativas de login, bem-sucedidas ou não. Essencial para auditoria e detecção de fraude.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador único |
| `usuario_id` | BIGINT UNSIGNED FK | Referência a `usuarios` |
| `ip_origem` | VARCHAR(45) | Endereço IP (suporta IPv6) |
| `user_agent` | VARCHAR(512) | Identificação do dispositivo/browser |
| `sucesso` | TINYINT(1) | `1` = autenticado, `0` = falhou |
| `motivo_falha` | VARCHAR(100) | Descrição da falha (senha incorreta, bloqueio…) |
| `criado_em` | DATETIME | Timestamp do evento |

---

### 🏦 `tipos_conta`

Catálogo dos tipos de conta disponíveis, com suas características financeiras.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | TINYINT UNSIGNED PK | Identificador |
| `nome` | VARCHAR(80) UNIQUE | Ex: Conta Corrente, Poupança |
| `permite_saldo_neg` | TINYINT(1) | Habilita cheque especial |
| `limite_saldo_neg` | DECIMAL(15,2) | Valor máximo de saldo negativo |
| `taxa_manutencao` | DECIMAL(8,4) | Taxa mensal em percentual |
| `rendimento_diario` | DECIMAL(10,8) | Rendimento automático (poupança) |

---

### 💳 `contas`

Coração do sistema. Representa cada conta bancária, com controle de saldo e status.

| Coluna | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | ✅ PK | Identificador único |
| `numero` | VARCHAR(20) | ✅ UNIQUE | Número da conta |
| `digito` | CHAR(1) | ✅ | Dígito verificador |
| `agencia` | VARCHAR(10) | ✅ | Código da agência |
| `tipo_conta_id` | TINYINT UNSIGNED | ✅ FK | Referência a `tipos_conta` |
| `titular_id` | BIGINT UNSIGNED | ✅ FK | Titular principal (`pessoas`) |
| `moeda` | CHAR(3) | ✅ | Moeda (padrão `BRL`) |
| `saldo` | DECIMAL(19,4) | ✅ | Saldo atual (4 casas decimais) |
| `limite_credito` | DECIMAL(15,2) | ✅ | Limite de crédito rotativo |
| `status` | ENUM | ✅ | `ATIVA`, `BLOQUEADA`, `ENCERRADA`, `PENDENTE` |
| `data_abertura` | DATE | ✅ | Data de abertura |
| `data_encerramento` | DATE | ❌ | Data de encerramento |

> ⚠️ **RN04:** O trigger `trg_valida_saldo_debito` impede que o saldo ultrapasse o `limite_saldo_neg` configurado no tipo da conta.

---

### 👥 `conta_cotitulares`

Relacionamento N:M entre contas e pessoas, permitindo contas conjuntas.

| Coluna | Tipo | Descrição |
|---|---|---|
| `conta_id` | BIGINT UNSIGNED FK | Conta bancária |
| `pessoa_id` | BIGINT UNSIGNED FK | Cotitular |
| `desde` | DATE | Data de inclusão como cotitular |

**PK composta:** `(conta_id, pessoa_id)`

---

### 🏷️ `categorias_transacao`

Hierarquia de categorias para classificação das transações. Suporta subcategorias via auto-relacionamento.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | SMALLINT UNSIGNED PK | Identificador |
| `nome` | VARCHAR(80) UNIQUE | Ex: Alimentação, Salário |
| `tipo` | ENUM | `RECEITA`, `DESPESA`, `NEUTRO` |
| `icone` | VARCHAR(50) | Ícone para o front-end |
| `pai_id` | SMALLINT UNSIGNED FK | Categoria pai (para subcategorias) |

**Auto-relacionamento:** `pai_id → id` (hierarquia de até N níveis)

---

### 💸 `transacoes`

Tabela central de movimentações financeiras. Toda entrada ou saída de dinheiro é registrada aqui.

| Coluna | Tipo | Obrigatório | Descrição |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | ✅ PK | Identificador único |
| `uuid` | CHAR(36) | ✅ UNIQUE | UUID para idempotência de requisições |
| `conta_origem_id` | BIGINT UNSIGNED | ❌ FK | Conta debitada (NULL = crédito externo) |
| `conta_destino_id` | BIGINT UNSIGNED | ❌ FK | Conta creditada (NULL = débito externo) |
| `categoria_id` | SMALLINT UNSIGNED | ❌ FK | Classificação da transação |
| `tipo` | ENUM | ✅ | `DEPOSITO`, `SAQUE`, `TRANSFERENCIA`, `PAGAMENTO`, `ESTORNO`, `TAXA`, `RENDIMENTO`, `AJUSTE` |
| `valor` | DECIMAL(19,4) | ✅ | Valor na moeda original |
| `moeda` | CHAR(3) | ✅ | Código da moeda |
| `taxa_cambio` | DECIMAL(14,6) | ✅ | Taxa de câmbio para BRL |
| `valor_brl` | DECIMAL(19,4) | ✅ | Valor convertido em BRL |
| `descricao` | VARCHAR(500) | ❌ | Descrição livre |
| `referencia_ext` | VARCHAR(100) | ❌ | ID externo (PIX end-to-end, TED…) |
| `status` | ENUM | ✅ | `PENDENTE`, `PROCESSANDO`, `CONCLUIDA`, `CANCELADA`, `ESTORNADA` |
| `agendada_para` | DATETIME | ❌ | Data/hora do agendamento (NULL = imediata) |
| `processada_em` | DATETIME | ❌ | Timestamp da conclusão |
| `criado_por` | BIGINT UNSIGNED | ✅ FK | `usuarios.id` que gerou a transação |

**Constraints:**
- `chk_valor_positivo` — valor > 0
- `chk_transferencia` — tipo TRANSFERENCIA exige origem e destino
- `chk_deposito` — tipo DEPOSITO exige conta destino

---

### ↩️ `estornos`

Rastreia o vínculo entre uma transação original e sua transação de estorno.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `transacao_orig_id` | BIGINT UNSIGNED FK | Transação que foi estornada |
| `transacao_est_id` | BIGINT UNSIGNED FK UNIQUE | Nova transação de estorno |
| `motivo` | VARCHAR(500) | Justificativa obrigatória |
| `aprovado_por` | BIGINT UNSIGNED FK | Usuário que autorizou |

> ⚠️ **RN10:** O trigger `trg_valida_estorno` bloqueia estornos de transações que não estejam com status `CONCLUIDA`.

---

### 💳 `cartoes`

Registra cartões de débito, crédito e virtuais vinculados às contas.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `conta_id` | BIGINT UNSIGNED FK | Conta vinculada |
| `numero_hash` | VARCHAR(255) UNIQUE | Hash do número do cartão (PCI-DSS) |
| `ultimos_4` | CHAR(4) | Últimos 4 dígitos (exibição) |
| `bandeira` | ENUM | `VISA`, `MASTERCARD`, `ELO`, `AMEX`, `HIPERCARD` |
| `tipo` | ENUM | `DEBITO`, `CREDITO`, `VIRTUAL` |
| `limite` | DECIMAL(15,2) | Limite total (somente crédito) |
| `limite_disponivel` | DECIMAL(15,2) | Saldo de limite ainda utilizável |
| `validade` | DATE | Data de validade |
| `cvv_hash` | VARCHAR(255) | Hash do CVV |
| `nome_impresso` | VARCHAR(50) | Nome no cartão |
| `status` | ENUM | `ATIVO`, `BLOQUEADO`, `CANCELADO`, `AGUARDANDO` |

> ⚠️ **RN11:** Cartões de débito/virtual não podem ter `limite > 0`.

---

### 🧾 `faturas`

Representa a fatura mensal de um cartão de crédito.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `cartao_id` | BIGINT UNSIGNED FK | Cartão de crédito |
| `mes_referencia` | DATE | Primeiro dia do mês de competência |
| `valor_total` | DECIMAL(15,2) | Soma dos lançamentos |
| `valor_minimo` | DECIMAL(15,2) | Valor mínimo para pagamento |
| `vencimento` | DATE | Data de vencimento |
| `status` | ENUM | `ABERTA`, `FECHADA`, `PAGA`, `PARCIAL`, `ATRASADA` |
| `paga_em` | DATETIME | Timestamp do pagamento |

**Constraints:**
- `chk_vencimento` — vencimento ≥ criação + 15 dias (**RN12**)
- `chk_minimo` — valor mínimo ≥ 15% do total (**RN13**)
- `uq_fatura_mes` — única fatura por cartão por mês

---

### 📝 `fatura_lancamentos`

Itens individuais de uma fatura, incluindo parcelas de compras parceladas.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `fatura_id` | BIGINT UNSIGNED FK | Fatura à qual pertence |
| `transacao_id` | BIGINT UNSIGNED FK | Transação de origem |
| `valor` | DECIMAL(15,2) | Valor da parcela/lançamento |
| `parcela_atual` | TINYINT UNSIGNED | Número da parcela atual |
| `total_parcelas` | TINYINT UNSIGNED | Total de parcelas da compra |
| `descricao` | VARCHAR(300) | Descrição do lançamento |

---

### 💰 `emprestimos`

Controla empréstimos e financiamentos contratados pelos clientes.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `conta_id` | BIGINT UNSIGNED FK | Conta vinculada ao empréstimo |
| `modalidade` | ENUM | `PESSOAL`, `CONSIGNADO`, `IMOBILIARIO`, `VEICULO`, `EMPRESARIAL` |
| `valor_solicitado` | DECIMAL(15,2) | Valor pleiteado pelo cliente |
| `valor_aprovado` | DECIMAL(15,2) | Valor efetivamente aprovado |
| `taxa_juros_mensal` | DECIMAL(8,6) | Ex: `0.019` = 1,9% a.m. |
| `prazo_meses` | SMALLINT UNSIGNED | Duração do contrato (1–360 meses) |
| `parcela_valor` | DECIMAL(15,2) | Valor da parcela calculada |
| `saldo_devedor` | DECIMAL(15,2) | Saldo devedor atual |
| `dia_vencimento` | TINYINT UNSIGNED | Dia do mês para vencimento (1–28) |
| `sistema_amortizacao` | ENUM | `SAC`, `PRICE`, `SAF` |
| `status` | ENUM | `SOLICITADO`, `EM_ANALISE`, `APROVADO`, `ATIVO`, `QUITADO`, `INADIMPLENTE`, `CANCELADO` |

---

### 📅 `parcelas_emprestimo`

Cronograma de amortização gerado no momento da contratação do empréstimo.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `emprestimo_id` | BIGINT UNSIGNED FK | Empréstimo de origem |
| `numero` | SMALLINT UNSIGNED | Número sequencial da parcela |
| `vencimento` | DATE | Data de vencimento |
| `valor_principal` | DECIMAL(15,2) | Amortização do principal |
| `valor_juros` | DECIMAL(15,2) | Juros do período |
| `valor_total` | DECIMAL(15,2) | Total = principal + juros |
| `valor_pago` | DECIMAL(15,2) | Valor efetivamente pago |
| `multa` | DECIMAL(15,2) | Multa por atraso |
| `status` | ENUM | `ABERTA`, `PAGA`, `ATRASADA`, `RENEGOCIADA` |
| `transacao_id` | BIGINT UNSIGNED FK | Transação que liquidou a parcela |

**Constraint:** `chk_total_parcela` — `valor_total = valor_principal + valor_juros` (**RN17**)

---

### 📈 `produtos_investimento`

Catálogo de produtos financeiros disponíveis para aplicação.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | SMALLINT UNSIGNED PK | Identificador |
| `nome` | VARCHAR(100) UNIQUE | Nome do produto |
| `tipo` | ENUM | `CDB`, `LCI`, `LCA`, `TESOURO`, `FUNDO`, `ACOES`, `CRIPTO`, `DEBENTURE` |
| `indexador` | ENUM | `PREFIXADO`, `CDI`, `SELIC`, `IPCA`, `IGPM`, `OUTRO` |
| `taxa_base` | DECIMAL(10,6) | Taxa base anual (ex: `0.10` = 10% a.a.) |
| `percentual_indexador` | DECIMAL(7,4) | % do indexador (ex: `100.0` = 100% do CDI) |
| `prazo_minimo_dias` | INT UNSIGNED | Carência mínima em dias |
| `aporte_minimo` | DECIMAL(15,2) | Valor mínimo de investimento |
| `liquidez_dias` | INT UNSIGNED | Prazo para liquidação (0 = D+0) |
| `ir_tabela` | ENUM | `REGRESSIVA`, `ISENTO`, `FIXO` |

---

### 📊 `posicoes_investimento`

Posição atual de cada aplicação financeira de um cliente.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `conta_id` | BIGINT UNSIGNED FK | Conta investidora |
| `produto_id` | SMALLINT UNSIGNED FK | Produto aplicado |
| `data_aplicacao` | DATE | Data da aplicação |
| `data_vencimento` | DATE | Vencimento (NULL = sem prazo) |
| `valor_aplicado` | DECIMAL(19,4) | Valor inicial |
| `valor_atual` | DECIMAL(19,4) | Valor corrigido atual |
| `rendimento_bruto` | DECIMAL(19,4) | Ganho bruto total |
| `ir_retido` | DECIMAL(19,4) | Imposto de renda retido |
| `rendimento_liquido` | DECIMAL(19,4) | Ganho líquido (bruto − IR) |
| `status` | ENUM | `ATIVO`, `RESGATADO`, `VENCIDO` |

**Constraint:** `chk_rend_liq` — `rendimento_liquido = rendimento_bruto - ir_retido` (**RN20**)

---

### 🔑 `pix_chaves`

Chaves PIX registradas por cada conta. Válido para CPF, CNPJ, e-mail, telefone e aleatória.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `conta_id` | BIGINT UNSIGNED FK | Conta titular da chave |
| `tipo_chave` | ENUM | `CPF`, `CNPJ`, `EMAIL`, `TELEFONE`, `ALEATORIA` |
| `chave` | VARCHAR(255) UNIQUE | Valor da chave |
| `status` | ENUM | `ATIVA`, `INATIVA`, `PENDENTE` |

> ⚠️ **RN21:** O trigger `trg_limite_chaves_pix` limita em 5 chaves para PF e 20 para PJ.

---

### ⚡ `pix_transacoes`

Metadados específicos do PIX vinculados à tabela `transacoes`.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `transacao_id` | BIGINT UNSIGNED FK UNIQUE | Referência à transação |
| `end_to_end_id` | CHAR(32) UNIQUE | ID BACEN (obrigatório pelo SPI) |
| `chave_origem` | VARCHAR(255) | Chave PIX do pagador |
| `chave_destino` | VARCHAR(255) | Chave PIX do recebedor |
| `ispb_destino` | CHAR(8) | Código ISPB do banco recebedor |
| `nome_destino` | VARCHAR(255) | Nome do recebedor |
| `cpf_cnpj_destino` | VARCHAR(18) | Documento do recebedor |
| `tipo_pix` | ENUM | `PIX`, `PIX_QR`, `PIX_COPIA_COLA`, `PIX_AGENDADO` |
| `natureza` | ENUM | `TRANSFERENCIA`, `PAGAMENTO`, `DEVOLUCAO` |

---

### 💹 `tarifas`

Tabela de preços e cobrança de serviços por tipo de conta e evento.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | SMALLINT UNSIGNED PK | Identificador |
| `nome` | VARCHAR(100) | Nome da tarifa |
| `tipo_conta_id` | TINYINT UNSIGNED FK | NULL = aplica a todos os tipos |
| `evento` | VARCHAR(100) | Gatilho (ex: `SAQUE_LOTERICO`, `TED_SAIDA`) |
| `valor_fixo` | DECIMAL(10,4) | Cobrança fixa em R$ |
| `percentual` | DECIMAL(8,6) | Percentual sobre o valor |
| `valor_minimo` | DECIMAL(10,4) | Piso da tarifa |
| `valor_maximo` | DECIMAL(10,4) | Teto da tarifa (NULL = sem teto) |
| `isencoes_mes` | TINYINT UNSIGNED | Quantidade de isenções mensais |
| `vigente_de` | DATE | Início da vigência |
| `vigente_ate` | DATE | Fim da vigência (NULL = vigente) |

---

### 🔔 `notificacoes`

Central de mensagens enviadas aos usuários pelos diversos canais disponíveis.

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `usuario_id` | BIGINT UNSIGNED FK | Destinatário |
| `titulo` | VARCHAR(200) | Título da notificação |
| `mensagem` | TEXT | Conteúdo completo |
| `canal` | ENUM | `EMAIL`, `SMS`, `PUSH`, `WHATSAPP` |
| `lida` | TINYINT(1) | Flag de leitura |
| `enviada` | TINYINT(1) | Flag de envio |
| `enviada_em` | DATETIME | Timestamp do envio |

---

### 🔒 `auditoria_saldo`

Trilha de auditoria imutável de cada variação de saldo. Essencial para conformidade regulatória (BACEN, SOX).

| Coluna | Tipo | Descrição |
|---|---|---|
| `id` | BIGINT UNSIGNED PK | Identificador |
| `conta_id` | BIGINT UNSIGNED FK | Conta afetada |
| `transacao_id` | BIGINT UNSIGNED FK | Transação causadora (pode ser NULL para ajustes) |
| `saldo_anterior` | DECIMAL(19,4) | Saldo antes da operação |
| `variacao` | DECIMAL(19,4) | Delta (positivo = crédito, negativo = débito) |
| `saldo_posterior` | DECIMAL(19,4) | Saldo após a operação |
| `operador_id` | BIGINT UNSIGNED FK | Usuário que realizou a operação |
| `criado_em` | DATETIME | Timestamp do registro |

> ℹ️ Esta tabela é populada automaticamente pelo trigger `trg_auditoria_saldo` a cada atualização de saldo em `contas`.

---

## Relacionamentos

```
pessoas           1 ──── 1    usuarios
pessoas           1 ──── N    contas          (titular_id)
pessoas           N ──── N    contas          (conta_cotitulares)
pessoas           1 ──── 1    enderecos
paises            1 ──── N    enderecos

tipos_conta       1 ──── N    contas
contas            1 ──── N    transacoes      (conta_origem_id)
contas            1 ──── N    transacoes      (conta_destino_id)
contas            1 ──── N    cartoes
contas            1 ──── N    emprestimos
contas            1 ──── N    posicoes_investimento
contas            1 ──── N    pix_chaves

transacoes        1 ──── 1    estornos        (transacao_orig_id)
transacoes        1 ──── 1    estornos        (transacao_est_id)
transacoes        1 ──── 1    pix_transacoes
transacoes        1 ──── N    fatura_lancamentos
transacoes        1 ──── 1    parcelas_emprestimo

cartoes           1 ──── N    faturas
faturas           1 ──── N    fatura_lancamentos

emprestimos       1 ──── N    parcelas_emprestimo

produtos_invest.  1 ──── N    posicoes_investimento

categorias        1 ──── N    categorias      (hierarquia pai/filho)
categorias        1 ──── N    transacoes

usuarios          1 ──── N    log_autenticacao
usuarios          1 ──── N    notificacoes
usuarios          1 ──── N    auditoria_saldo (operador_id)
```

---

## Regras de Negócio

| ID | Descrição | Implementação |
|---|---|---|
| RN01 | CPF deve ter 11 dígitos; CNPJ deve ter 14 dígitos | CHECK em `pessoas` |
| RN02 | Pessoa Jurídica não pode ter data de nascimento | CHECK em `pessoas` |
| RN03 | Bloqueio automático após 5 tentativas de login falhas por 30 minutos | Trigger `trg_bloqueio_usuario` |
| RN04 | Saldo não pode ultrapassar o limite negativo do tipo de conta | Trigger `trg_valida_saldo_debito` |
| RN05 | Data de encerramento da conta deve ser ≥ data de abertura | CHECK em `contas` |
| RN06 | Valor de toda transação deve ser positivo (> 0) | CHECK em `transacoes` |
| RN07 | Taxa de câmbio deve ser positiva | CHECK em `transacoes` |
| RN08 | Transferência exige conta de origem e de destino preenchidas | CHECK em `transacoes` |
| RN09 | Depósito exige conta de destino preenchida | CHECK em `transacoes` |
| RN10 | Apenas transações com status `CONCLUIDA` podem ser estornadas | Trigger `trg_valida_estorno` |
| RN11 | Cartões de débito e virtuais não podem ter limite de crédito | CHECK em `cartoes` |
| RN12 | Vencimento de fatura deve ser no mínimo 15 dias após a criação | CHECK em `faturas` |
| RN13 | Pagamento mínimo deve ser ≥ 15% do valor total da fatura | CHECK em `faturas` |
| RN14 | Taxa de juros do empréstimo deve estar entre 0% e 100% ao mês | CHECK em `emprestimos` |
| RN15 | Prazo do empréstimo entre 1 e 360 meses | CHECK em `emprestimos` |
| RN16 | Dia de vencimento da parcela entre 1 e 28 | CHECK em `emprestimos` |
| RN17 | valor_total da parcela = valor_principal + valor_juros | CHECK em `parcelas_emprestimo` |
| RN18 | Multa só pode existir em parcelas com status `ATRASADA` ou `PAGA` | CHECK em `parcelas_emprestimo` |
| RN19 | Valor aplicado deve ser ≥ aporte mínimo do produto | Trigger `trg_aporte_minimo` |
| RN20 | rendimento_liquido = rendimento_bruto − ir_retido | CHECK em `posicoes_investimento` |
| RN21 | Máximo 5 chaves PIX para PF e 20 para PJ | Trigger `trg_limite_chaves_pix` |

---

## Triggers

| Trigger | Tabela | Evento | Ação |
|---|---|---|---|
| `trg_bloqueio_usuario` | `usuarios` | AFTER UPDATE | Bloqueia por 30 min após 5 falhas (RN03) |
| `trg_valida_saldo_debito` | `contas` | BEFORE UPDATE | Impede saldo abaixo do limite negativo (RN04) |
| `trg_auditoria_saldo` | `contas` | AFTER UPDATE | Insere registro em `auditoria_saldo` automaticamente |
| `trg_conta_ativa_transacao` | `transacoes` | BEFORE INSERT | Bloqueia transação em conta não ATIVA |
| `trg_limite_chaves_pix` | `pix_chaves` | BEFORE INSERT | Limita chaves PIX por tipo de pessoa (RN21) |
| `trg_valida_estorno` | `estornos` | BEFORE INSERT | Valida status da transação original (RN10) |
| `trg_aporte_minimo` | `posicoes_investimento` | BEFORE INSERT | Valida aporte mínimo do produto (RN19) |

---

## Views

### `vw_extrato`

Extrato simplificado de transações com nome das contas e categoria.

```sql
SELECT * FROM vw_extrato
WHERE conta_origem = '00001-2'
  AND processada_em >= '2025-01-01';
```

**Colunas:** `id`, `uuid`, `conta_origem`, `conta_destino`, `tipo`, `valor`, `moeda`, `descricao`, `status`, `processada_em`, `categoria`

---

### `vw_posicao_investimentos`

Posição consolidada de todos os investimentos ativos com rentabilidade calculada.

```sql
SELECT * FROM vw_posicao_investimentos
WHERE status = 'ATIVO'
ORDER BY rentabilidade_pct DESC;
```

**Colunas:** `conta`, `titular`, `produto`, `tipo`, `valor_aplicado`, `valor_atual`, `rendimento_liquido`, `rentabilidade_pct`, `data_aplicacao`, `data_vencimento`, `status`

---

### `vw_inadimplencia`

Carteira de crédito inadimplente com agrupamento por cliente.

```sql
SELECT * FROM vw_inadimplencia
WHERE valor_em_atraso > 1000
ORDER BY vencimento_mais_antigo ASC;
```

**Colunas:** `emprestimo_id`, `cliente`, `cpf_cnpj`, `modalidade`, `saldo_devedor`, `parcelas_atrasadas`, `valor_em_atraso`, `vencimento_mais_antigo`

---

## Dados Iniciais (Seed)

O script inclui dados mínimos para o sistema funcionar:

**Países:** Brasil (BRL), Estados Unidos (USD), União Europeia (EUR)

**Tipos de Conta:**
- Conta Corrente
- Conta Poupança (rendimento diário: 0,025%)
- Conta Universitária
- Conta PJ (taxa manutenção: 0,1% a.m.)
- Conta com Cheque Especial (limite negativo R$ 1.000)
- Conta Investimento

**Categorias de Transação:** Alimentação, Transporte, Saúde, Educação, Lazer, Moradia, Salário, Investimentos, Outros Créditos, Tarifas Bancárias, Transferência, Ajuste

---

## Guia de Integração

### Criando um novo cliente e conta

```sql
-- 1. Inserir endereço
INSERT INTO enderecos (logradouro, numero, cidade, estado, cep, pais_id)
VALUES ('Rua das Flores', '100', 'São Paulo', 'SP', '01310-100', 1);

-- 2. Inserir pessoa
INSERT INTO pessoas (tipo, nome_razao, cpf_cnpj, email, endereco_id)
VALUES ('PF', 'João da Silva', '123.456.789-09', 'joao@email.com', LAST_INSERT_ID());

-- 3. Criar usuário
INSERT INTO usuarios (pessoa_id, username, senha_hash, perfil)
VALUES (LAST_INSERT_ID(), 'joao.silva', '$2b$12$hash...', 'CLIENTE');

-- 4. Abrir conta
INSERT INTO contas (numero, digito, agencia, tipo_conta_id, titular_id, data_abertura, status)
VALUES ('000012345', '7', '0001', 1, @pessoa_id, CURDATE(), 'ATIVA');
```

---

### Registrando uma transferência

```sql
-- Use transação de banco para garantir atomicidade
START TRANSACTION;

-- 1. Inserir a transação
INSERT INTO transacoes (conta_origem_id, conta_destino_id, tipo, valor, moeda, valor_brl, taxa_cambio, descricao, status, criado_por)
VALUES (1, 2, 'TRANSFERENCIA', 500.00, 'BRL', 500.00, 1.0, 'Pagamento de aluguel', 'CONCLUIDA', 1);

-- 2. Atualizar saldos (os triggers de auditoria disparam automaticamente)
UPDATE contas SET saldo = saldo - 500.00 WHERE id = 1;
UPDATE contas SET saldo = saldo + 500.00 WHERE id = 2;

-- 3. Confirmar
UPDATE transacoes SET processada_em = NOW() WHERE id = LAST_INSERT_ID();

COMMIT;
```

---

### Idempotência de transações

Antes de inserir qualquer transação, verifique o `uuid` para evitar duplicatas:

```sql
SELECT id, status FROM transacoes WHERE uuid = 'seu-uuid-aqui';
-- Se retornar resultado, não insira novamente
```

---

### Consultas frequentes

```sql
-- Extrato da conta nos últimos 30 dias
SELECT * FROM vw_extrato
WHERE conta_origem = '000012345' OR conta_destino = '000012345'
  AND processada_em >= NOW() - INTERVAL 30 DAY;

-- Saldo atual
SELECT numero, saldo, moeda FROM contas WHERE id = 1;

-- Chaves PIX ativas de uma conta
SELECT tipo_chave, chave FROM pix_chaves
WHERE conta_id = 1 AND status = 'ATIVA';

-- Parcelas em atraso de um cliente
SELECT e.modalidade, pe.numero, pe.vencimento, pe.valor_total, pe.valor_pago
FROM parcelas_emprestimo pe
JOIN emprestimos e ON e.id = pe.emprestimo_id
JOIN contas c ON c.id = e.conta_id
WHERE c.titular_id = @pessoa_id AND pe.status = 'ATRASADA';
```

---

### Boas Práticas

- **Sempre use transações (`START TRANSACTION … COMMIT`)** ao movimentar saldo entre contas
- **Nunca atualize `auditoria_saldo` diretamente** — ela é populada pelo trigger
- **Use o campo `uuid`** em `transacoes` para garantir idempotência em integrações externas
- **Não armazene número de cartão em texto puro** — use apenas `numero_hash` e `ultimos_4`
- **O campo `valor_brl`** em transações deve sempre ser calculado antes da inserção, mesmo para transações em BRL (`taxa_cambio = 1`)
- **Atualizações de `saldo`** em `contas` disparam automaticamente o trigger de auditoria — não é necessário inserir em `auditoria_saldo` manualmente

---

*Documentação gerada para o script `sistema_financeiro.sql` v1.0*
