# Desapego Operacional

Aplicativo Flutter com catálogo filtrável, favoritos, perfil com anúncios do usuário e cadastro pelo telefone e número de polícia. O catálogo busca os anúncios de 6 em 6 conforme a rolagem (o índice `createdAt` nas regras evita que o banco envie todos de uma vez) e mostra apenas anúncios do Realtime Database; não há produtos de demonstração. Os cards e a imagem no detalhe mantêm a proporção da foto enviada. Cada anúncio abre em um bottom sheet com informações e botão para conversar pelo WhatsApp.

Categorias são registros em `categories/{id}` com `name` e `iconKey`. O administrador cadastra nome e escolhe um ícone no painel; essas categorias aparecem como botões arredondados no catálogo e como opções ao publicar um produto. O preço pode ser informado em reais, marcado como **A combinar** ou como **Grátis**. O cabeçalho fixo tem o nome do sistema, que recarrega a tela inicial (assim como o botão Catálogo, quando já se está nele), e uma lupa que abre a pesquisa. A seção **Meus favoritos** lista os anúncios salvos pelo usuário. Um anúncio aceita um carrossel de até 6 fotos em Base64 no Realtime Database ou um vídeo de até 1 minuto e 100 MB no Firebase Storage do projeto `orange-fast`. O banco principal guarda o endereço do vídeo, nunca os bytes. Os produtos guardam `favoriteClicks` e `viewsCount`; o primeiro aumenta a cada toque no botão de favorito e o segundo quando alguém abre o detalhe.

## Registro de acessos

Cada abertura do app, e cada entrada com senha, soma 1 em `acessos/m_{numero}` (militar, com nome e número) ou em `acessos/v_{ip}` (visitante). O IP público vem do serviço `api.ipify.org`. O administrador vê o total e a lista em **Área administrativa → Acessos ao sistema**, digitando a própria senha: a regra do banco só libera a leitura para uma consulta que leve a senha embaralhada dele. Um IP pode ser dividido por várias pessoas (mesmo Wi-Fi ou operadora) e mudar com o tempo, então a contagem de visitantes é aproximada.

## Visitantes

O app abre direto no catálogo, sem pedir entrada. O visitante vê, pesquisa e abre anúncios, e recebe as notificações com o app aberto. Para falar com o anunciante, informa nome e número de polícia: o número precisa estar em `policiais`, e os dois vão na mensagem do WhatsApp (o nome não é comparado com o da lista). A entrada é pedida ao tocar em **Anunciar** (o formulário abre logo depois de entrar) ou em **Entrar**. Os botões de favoritos só aparecem para quem entrou. Sair da conta volta ao modo visitante. As notificações já vistas pelo visitante ficam só no aparelho.

## Entrada pelo número de polícia

A entrada pede o telefone. Se ele já tiver cadastro (`telefones/{telefone}`), o app pede só a senha; se não, pede também o número de polícia, que é procurado em `policiais/{numero}`, lista mantida pelo administrador, em que o campo `1` é o nome e o `3` é a unidade, mostrada no perfil; o endereço de foto do campo `2` não é usado. Se o número existir e estiver livre, o app grava ao lado desses campos `phone`, `createdAt`, `passwordSet`, `profileImageBase64`, `favorites` e `notificationsSeenAt`, e cria `telefones/{telefone}` com `number` e `name`. Se não existir, mostra um aviso com o botão **Solicitar Cadastro**, que abre o WhatsApp do administrador. Um número só aceita um telefone, e vice-versa.

No primeiro acesso, a pessoa cria uma senha de 6 caracteres (5 números e 1 letra, sem diferenciar maiúscula de minúscula), gravada embaralhada (HMAC-SHA256 repetido) em `senhas/{numero}`, que ninguém consegue ler. Para conferir, o app grava o resultado em `tentativas/{numero}`, e a regra só aceita se for igual. A sessão fica guardada no aparelho e continua aberta ao fechar o app, até tocar em **Sair da conta** no perfil.

Em **Editar dados**, no perfil, a pessoa altera nome, telefone, unidade e senha, sempre informando a senha atual. Nome e unidade editados ficam em `displayName` e `unit`, sem mudar os campos originais da lista. Trocar o telefone exige entrar de novo nos outros aparelhos. O telefone do administrador não pode ser trocado pelo app.

O nó antigo `users/{telefone}` só é lido no primeiro acesso, para aproveitar foto e favoritos. Os anúncios ligados ao telefone passam para o número de polícia. Ao atualizar a lista `policiais`, inclua ou edite registros: importar um JSON por cima do nó apaga os cadastros feitos pelo app.

O perfil com telefone `31982654515` vê o botão **Área administrativa**. O painel mostra usuários e anúncios, permite remover anúncios, gerenciar categorias e publicar um produto associado ao telefone e ao nome do anunciante informados (se o telefone já tiver cadastro, vale o nome dele). Se o telefone já tiver cadastro, o anúncio vai para o número de polícia dele; se não, fica ligado ao telefone e passa para o perfil quando a pessoa entrar. Esse bloqueio de administrador é feito só no app; o banco não consegue conferi-lo.

Na lista **Meus anúncios**, o usuário pode editar os dados do próprio anúncio. O painel admin também permite editar os anúncios publicados.

Campos de telefone aceitam somente números e formatam o telefone brasileiro. Preços aceitam apenas números e formatam reais com centavos. Avisos aparecem em uma camada sobre modais e bottom sheets.

A entrada não comprova que o telefone ou o número de polícia são de quem faz o primeiro acesso. Para isso, seria preciso um código por SMS.

## Firebase

1. Crie/ative o **Realtime Database** e confira a URL da instância. O padrão no app é `https://desapego-pmmg-default-rtdb.firebaseio.com`. Se a instância usar outra URL, passe-a ao executar:

   ```powershell
   flutter run -d chrome --dart-define=FIREBASE_DATABASE_URL=https://SUA-URL-DO-BANCO
   ```

2. Em **Realtime Database → Regras**, cole o conteúdo de [database.rules.json](database.rules.json). O app não usa Firebase Authentication. As regras impedem ler as senhas, baixar a lista `policiais` inteira, mudar os dados originais da lista e trocar nome, telefone ou senha de alguém sem a senha atual. Como não há autenticação, anúncios, fotos e favoritos ainda podem ser lidos e alterados por quem acessar o banco fora do app.

3. Para liberar uma nova senha a quem esqueceu, apague `senhas/{numero}` e `policiais/{numero}/passwordSet`. Na próxima entrada, o app pede para criar outra.

4. Parsa Android/iOS, registre os aplicativos nativos no Firebase e configure `google-services.json` / `GoogleService-Info.plist` e os identificadores nativos.

5. Ative o Firebase Storage no projeto `orange-fast` e configure as regras do bucket para permitir leitura dos vídeos e envio de arquivos de vídeo de até 100 MB. A conta própria do app não é uma credencial do Firebase Storage, portanto as regras do Storage precisam ser revisadas no Console antes de liberar o envio em produção.

## Rodar na Web

```powershell
flutter pub get
flutter run -d chrome
```
