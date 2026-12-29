# Desapego PMMG

Aplicativo Flutter com catálogo filtrável, favoritos, perfil e autenticação pelo Firebase Authentication com e-mail/senha ou Google. O catálogo busca anúncios de 6 em 6 conforme a rolagem e mostra apenas anúncios do Realtime Database. Cada anúncio abre em um bottom sheet com informações e botão para conversar pelo WhatsApp.

Categorias são registros em `categories/{id}` com `name` e `iconKey`. O administrador cadastra nome e escolhe um ícone no painel; essas categorias aparecem como botões arredondados no catálogo e como opções ao publicar um produto. O preço pode ser informado em reais, marcado como **A combinar** ou como **Grátis**. O cabeçalho fixo tem o nome do sistema, que recarrega a tela inicial (assim como o botão Catálogo, quando já se está nele), e uma lupa que abre a pesquisa. A seção **Meus favoritos** lista os anúncios salvos pelo usuário. Um anúncio aceita um carrossel de até 6 fotos em Base64 no Realtime Database ou um vídeo de até 1 minuto e 100 MB no Firebase Storage do projeto `orange-fast`. O banco principal guarda o endereço do vídeo, nunca os bytes. Os produtos guardam `favoriteClicks` e `viewsCount`; o primeiro aumenta a cada toque no botão de favorito e o segundo quando alguém abre o detalhe.

## Registro de acessos

Cada abertura do app registra uma conta autenticada em `acessos/u_{uid}` ou um visitante em `acessos/v_{ip}`. O IP público vem do serviço `api.ipify.org`. A conta administradora verificada vê a lista em **Área administrativa → Acessos ao sistema**. Um IP pode ser dividido por várias pessoas e mudar com o tempo, então a contagem de visitantes é aproximada.

## Visitantes

O app abre direto no catálogo. Visitantes veem, pesquisam e abrem anúncios. Para anunciar ou favoritar, a pessoa entra com e-mail/senha ou Google; não é necessário ter número de polícia cadastrado. A conta e os favoritos ficam associados ao UID do Firebase Authentication. Sair da conta volta ao modo visitante.

O Firebase Authentication mantém a sessão entre aberturas do app. A tela permite criar conta com e-mail e senha, entrar por e-mail e senha, redefinir a senha por e-mail ou continuar com Google. Contas de e-mail precisam confirmar o endereço para acessar a Área administrativa.

O perfil e os favoritos ficam em `users/{uid}`. Anúncios novos guardam esse UID em `ownerId`, permitindo que a pessoa edite os próprios anúncios. Anúncios antigos que usam telefone/número de polícia como `ownerId` continuam no catálogo e podem ser administrados. No primeiro acesso, o app exige um telefone de contato (sem confirmação por SMS) antes de abrir o perfil ou publicar, e passa para a conta os anúncios antigos com esse telefone, com ou sem o nono dígito e o 55. Anúncios que já pertencem a outra conta não mudam. A vinculação depende das regras atuais de `database.rules.json`.

A Área administrativa fica disponível para `maispraticodesenvolvimento@gmail.com`. A tela compara o e-mail autenticado e as regras do banco também conferem esse e-mail para ações administrativas.

Na lista **Meus anúncios**, o usuário pode editar os dados do próprio anúncio. O painel admin também permite editar os anúncios publicados.

Campos de telefone aceitam somente números e formatam o telefone brasileiro. Preços aceitam apenas números e formatam reais com centavos. Avisos aparecem em uma camada sobre modais e bottom sheets.

## Firebase

1. Crie/ative o **Realtime Database** e confira a URL da instância. O padrão no app é `https://desapego-pmmg-default-rtdb.firebaseio.com`. Se a instância usar outra URL, passe-a ao executar:

   ```powershell
   flutter run -d chrome --dart-define=FIREBASE_DATABASE_URL=https://SUA-URL-DO-BANCO
   ```

2. Em **Authentication → Sign-in method**, ative **E-mail/senha** e **Google**. Inclua o domínio publicado do app em **Authorized domains**.

3. Em **Realtime Database → Regras**, publique [database.rules.json](database.rules.json). O arquivo permite leitura pública do catálogo, exige login para gravar anúncios e restringe cada perfil/favorito ao próprio UID. As regras administrativas usam o e-mail `maispraticodesenvolvimento@gmail.com`.

4. Para Google Sign-In no Android, cadastre as fingerprints SHA-1 e SHA-256 no app Android do Firebase, habilite Google e baixe novamente `google-services.json` para incluir o cliente OAuth. No iOS, configure o `GoogleService-Info.plist` e o URL scheme do cliente OAuth. Na web, o Firebase usa o domínio autorizado e o popup Google.

5. Ative o Firebase Storage no projeto `orange-fast` e configure as regras do bucket para permitir leitura dos vídeos e envio de arquivos de vídeo de até 100 MB.

## Rodar na Web

```powershell
flutter pub get
flutter run -d chrome
```
