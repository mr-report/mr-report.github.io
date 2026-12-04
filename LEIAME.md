# Mr. Report – análise diária de confinamento

Robô que lê o relatório diário do TGC (PDF por e-mail), grava num banco de dados e
alimenta um app de celular que funciona também sem internet.

```
E-mail da fazenda (Gmail)  ──►  Robô (GitHub Actions, 21:30)  ──►  Banco (Supabase)  ──►  App (GitHub Pages, celular)
```

| Pasta | O que tem |
|---|---|
| `coletor/` | `leitor_tgc.py` (lê o PDF) e `coletar.py` (busca no e-mail e grava no banco) |
| `supabase/` | `01_banco.sql` (tabelas e funções), `02_cadastrar_fazendas.sql` (senhas), `03_botao_atualizar.sql` (botão Atualizar) e `04_fazendas_no_app.sql` (cadastro de fazendas pelo app) |
| `app/` | o app (uma página + funcionamento offline) |
| `.github/workflows/` | agendamento da coleta, publicação do app e "manter ativo" |
| `testes/` | testes locais do robô |

Nenhum dado de fazenda e nenhuma senha ficam neste repositório. Os dados ficam no
Supabase, e as senhas ficam nos *Secrets* do GitHub e no banco (criptografadas).
O registro das execuções do robô (aba *Actions*) também é público, por isso mostra só a
situação, sem nomes, e-mails ou números. O detalhe completo fica no banco e aparece no app
para o administrador.

---

## Implantação (uma vez)

### 1. Gmail da fazenda
1. Crie um Gmail exclusivo, por exemplo `piloto.mr.report@gmail.com`.
2. Ative a **Verificação em duas etapas** (Conta Google → Segurança).
3. Crie uma **senha de app** em <https://myaccount.google.com/apppasswords>, com o nome `robo-cocho`.
   Guarde as 16 letras.
4. Faça o PDF diário do TGC chegar nesse endereço. Pode ser incluindo o endereço no envio,
   ou com encaminhamento automático a partir do e-mail que recebe hoje.
   Pode arquivar os e-mails, mas **não apague**: o robô lê também os arquivados.

### 2. Supabase (banco)
1. Crie o projeto `mr-report`, na região *South America (São Paulo)*. Guarde a senha do banco.
2. Abra **SQL Editor → New query**, cole todo o conteúdo de `supabase/01_banco.sql` e clique em **Run**.
3. Abra uma nova query com `supabase/02_cadastrar_fazendas.sql`, troque as senhas e clique em **Run**.
4. Anote três coisas:
   - **URL do projeto**: em Project Settings → Data API, no formato `https://xxxx.supabase.co`.
   - **Chave pública**: em Project Settings → API Keys, a chave *publishable* (`sb_publishable_...`) ou *anon*.
   - **Conexão do banco**: no botão **Connect** (topo da tela) → *Session pooler* → copie a URI
     e troque `[YOUR-PASSWORD]` pela senha do banco. O robô precisa do *Session pooler*,
     porque a conexão "direta" não funciona no GitHub.

### 3. GitHub
1. O repositório é **público**: `mr-report/mr-report.github.io`. Depois, no repositório, abra **Settings → Secrets and variables → Actions → New repository secret** e crie dois secrets:
   - `DATABASE_URL`: a URI do Session pooler, com a senha já colocada.
   - `FAZENDAS`: uma lista com o e-mail de cada fazenda, no formato abaixo.
     ```json
     [{"id": "grao-para", "email": "piloto.mr.report@gmail.com", "senha_app": "abcd efgh ijkl mnop", "remetente": ""}]
     ```
     O `id` precisa ser igual ao usado no passo 2.3. O campo `remetente` é opcional: se preenchido,
     o robô só aceita e-mails vindos desse endereço ou domínio.
2. Abra **Settings → Pages → Build and deployment → Source** e escolha **GitHub Actions**.
3. Edite `app/config.js` com a URL e a chave pública do passo 2.4. Essas duas podem ficar visíveis.
4. Abra **Actions → Coleta diária → Run workflow**. Em "dias", use `120` para importar o histórico
   que já está no e-mail. Depois de cerca de 1 minuto, deve aparecer ✅.
5. O app fica em **https://mr-report.github.io** (organização `mr-report`, repositório `mr-report.github.io`). No celular, abra o endereço e use
   "Adicionar à tela de início".

### 4. Botão "Atualizar" (faz o robô conferir o e-mail na hora)
Serve para quando o relatório chega fora do horário. O banco precisa de uma chave para
pedir ao GitHub que rode o robô.
1. No GitHub, abra sua foto → **Settings → Developer settings → Personal access tokens → Fine-grained tokens → Generate new token**.
   - Nome: `mr-report-botao`. Em validade, escolha a mais longa disponível e anote a data para renovar.
   - Em *Resource owner*, escolha a organização **mr-report**; em *Repository access*, **Only select repositories → mr-report.github.io**.
   - Em *Permissions → Repository permissions*, deixe **Actions: Read and write**. As outras ficam sem acesso.
   - Clique em **Generate token** e copie o token (começa com `github_pat_`).
2. No Supabase (SQL Editor), rode `supabase/03_botao_atualizar.sql` inteiro.
3. Ainda no SQL Editor, rode só as duas linhas de configuração do final desse arquivo, sem o `--` do começo,
   com o repositório `mr-report/mr-report.github.io` e o token.
   O token fica guardado criptografado no *Vault* do Supabase, nunca no app nem no repositório.
4. No app, toque em **Atualizar**. O robô roda em 1 a 3 minutos, e o app avisa se chegou relatório novo.
   Para evitar excesso, o banco aceita no máximo um pedido a cada 3 minutos. Quem tocar nesse
   intervalo apenas acompanha o pedido que já está em andamento.

---

## Rotina automática
- **21:30, 22:30 e 23:30**: o robô busca o PDF do dia. Ele só lê o e-mail, sem marcar como lido e sem apagar nada.
- **07:00**: última tentativa e conferência. Se faltar o relatório de ontem, a execução fica ❌ e o
  GitHub manda um e-mail para o dono do repositório.
- **Dia 1 de cada mês**: um passo grava só a data num arquivo, porque o GitHub desliga
  agendamentos de repositórios públicos sem atividade por 60 dias.
- Um relatório reenviado para o mesmo dia **substitui** o anterior, para correções.
  Um PDF que não é o relatório TGC é ignorado e aparece uma vez no registro.
- O administrador vê a situação da coleta no app, em **Cadastros → Coleta automática**,
  incluindo o horário da última execução do robô.
- Fora desses horários, qualquer usuário pode tocar em **Atualizar** no app para o robô conferir o e-mail na hora.

### 5. Cadastro de fazendas pelo app
1. No Supabase (SQL Editor), rode `supabase/04_fazendas_no_app.sql` inteiro, uma vez.
2. No app, entre como administrador e abra a aba **Fazendas (ADM)**.
3. Em cada fazenda, clique em **Editar** e preencha o **e-mail** e a **senha de app do Gmail**. A senha de app vai
   direto para o cofre criptografado do Supabase (Vault) e não pode ser lida de volta, nem pelo app.
4. Depois que todas as fazendas estiverem com "e-mail configurado", o secret `FAZENDAS` do GitHub deixa de ser
   necessário. Pode apagá-lo. Enquanto existir, ele só vale para fazendas que não estejam configuradas no app.

### 6. Vários sistemas de relatório (TGC, Feed Manager, FarmTell) e envio manual
1. No Supabase (SQL Editor), rode `supabase/05_varios_sistemas.sql` inteiro, uma vez.
2. Em **Fazendas (ADM)**, cada fazenda tem o campo **Sistema que gera o relatório**. O robô confere se o PDF que
   chegou é mesmo desse sistema; se não for, registra o erro na fazenda e não grava nada.
3. **Inserir PDF** (ao lado de Atualizar, para todos) e **Inserir relatório (PDF)** (aba Fazendas, ADM): envia um ou vários PDFs de uma vez pelo próprio app. A equipe só envia para a própria fazenda. O arquivo fica guardado no banco,
   o robô é acionado na hora e o resultado aparece embaixo da fazenda em 1 a 3 minutos.
4. Diferenças por sistema:
   - TGC: média curta de 5 dias, consumo de ontem e leitura de cocho vêm no relatório.
   - Feed Manager: média curta de 3 dias; não traz consumo de ontem (o app usa o relatório do dia anterior, quando
     existe) nem leitura de cocho (as verificações de escore não aparecem). Baias sem trato são ignoradas.
   - FarmTell ("Relatório Lotes Ativos"): média curta de 3 dias (inclui o dia), consumo do dia anterior e escore
     D-2, D-1 e do dia (notas de -2 a 2; negativa = cocho limpo). O "Critério" (nome do dono) é ignorado.

### 7. Reforço de segurança
1. No Supabase (SQL Editor), rode `supabase/06_seguranca.sql` inteiro, uma vez (depois de recarregar o app).
2. Troque a senha do administrador (mínimo 8 caracteres) com `select public.definir_senha_adm('SUA-SENHA');`
   e feche a aba sem salvar a consulta.
3. O que o 06 faz: trava o login depois de 10 senhas erradas em 15 min no mesmo aparelho (e de 150 no total);
   exige senha de equipe com 6+ caracteres; limita os envios de PDF (40 esperando leitura e 120 por dia por
   fazenda); apaga do banco os PDFs já lidos.
4. Robô: PDF com mais de 60 páginas, mais de 15 MB, data no futuro, corrompido ou que demore mais de 90 s
   é recusado e avisado, sem travar as outras fazendas. No filtro de remetente vale só o endereço do e-mail.

### 8. Pessoas: administradores e técnicos com nome
1. No Supabase (SQL Editor), rode `supabase/07_pessoas.sql` inteiro (depois de recarregar o app).
2. Na mesma tela, rode só a última linha do arquivo, trocando pelo seu nome e usuário (nome.sobrenome):
   `select public.definir_primeiro_adm('Seu Nome', 'nome.sobrenome');` – a senha é a de administrador atual.
   A partir daí, a senha de administrador sozinha não entra mais: use usuário + senha.
3. Aba **Pessoas** (administrador): cadastre técnicos (fazendas marcadas, Cadastros e Comparativo) e outros administradores.
4. A equipe da fazenda continua entrando só com a senha da fazenda (Vistoria, Análise, Baias, Inserir PDF, Atualizar).
5. Cadastros guarda quem salvou e quando; "Histórico de alterações" mostra o que mudou e o administrador pode restaurar uma versão.

### 9. Aba Relatórios (PDFs originais)
1. No Supabase (SQL Editor), rode `supabase/08_relatorios.sql` (depois do 07).
2. Os PDFs dos últimos 30 dias ficam no banco e abrem na hora. Os mais antigos ficam no Gmail da fazenda:
   "Buscar no e-mail" pede ao robô, que traz o PDF em 1 a 3 minutos (fica 1 dia no banco).
3. Os PDFs enviados pelo app são gravados pelo robô no Gmail da fazenda, na pasta "Mr Report" (o robô ignora essas
   cópias na leitura). Fazenda sem e-mail configurado: o PDF enviado pelo app fica só 30 dias.
4. Todos com acesso à fazenda veem a aba.

### 10. Relatórios antigos enviados depois
Rode `supabase/09_lista_relatorios.sql`. Com ele o app compara a lista de relatórios do servidor com a do aparelho e
baixa só os dias que faltam ou foram reenviados (inclusive históricos antigos carregados de uma vez). Sem ele, o app
baixa o período inteiro a cada atualização (funciona, mas gasta mais internet).

### 11. Remover relatório
Rode `supabase/10_remover_relatorio.sql` (depois do 08). Na aba Relatórios, administrador e técnico veem o botão
"Remover": se era o PDF em uso, o dia sai das análises; o robô passa a ignorar aquele e-mail. O PDF continua guardado;
para voltar, envie de novo pelo "Inserir PDF".

## Manutenção
- **Nova fazenda**: no app, aba **Fazendas (ADM) → + Nova fazenda**. Preencha nome, senha da equipe, e-mail e senha de app.
  Não precisa mexer no Supabase nem no GitHub.
- **Desativar fazenda**: na mesma aba, **Editar → Opções avançadas → desmarcar "Fazenda ativa"**. Ela some do app,
  a coleta para e os dados continuam guardados.
- **Token do botão vencido**: o app mostra "Não consegui acionar o robô (GitHub 401)". Gere um token novo e rode
  `select vault.update_secret((select id from vault.secrets where name='github_token'), 'NOVO_TOKEN');`
- **Trocar senha**: rode `definir_fazenda(...)` ou `definir_senha_adm(...)` de novo. Quem estava logado com a senha antiga sai.
- **Importar um PDF solto** (no computador, com `DATABASE_URL` configurada):
  `python coletor/coletar.py --arquivo relatorio.pdf --fazenda grao-para`
- **Supabase gratuito**: o projeto é pausado após 7 dias sem atividade. A coleta diária grava no banco
  todos os dias, o que o mantém ativo.

## Testes locais
`testes/teste_coleta.py` simula uma caixa de e-mail com os PDFs de exemplo e confere a gravação,
a repetição, a senha errada, o reenvio corrigido e a conferência de relatório faltando.
