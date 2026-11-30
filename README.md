<div align="center">
  <img src="./senai-logo.png" alt="Logo SENAI" width="200">
  
  # 🌳 Arboriza SP — Sistema de Gestão de Espaços Verdes

  <p>Projeto desenvolvido na escola <strong>SENAI A. Jacob Lafer</strong>.</p>

  <img src="https://img.shields.io/badge/Status-Conclu%C3%ADdo-success?style=for-the-badge" alt="Status Concluído">
</div>

---

## 📌 Sobre o Projeto

Este repositório foi desenvolvido para fins educacionais.

A **Arboriza SP** é uma empresa fictícia criada com o objetivo de democratizar o acesso a espaços verdes pelo estado de São Paulo. O sistema conta com integração completa a banco de dados e oferece as seguintes funcionalidades:

- **Visualização de Dados:** Consulta e listagem das informações cadastradas no sistema.
- **Inserção de Registros:** Cadastro de novos dados diretamente na base.
- **Exclusão de Registros:** Remoção controlada de informações do banco de dados.
- **Controle de Usuários:** Sistema com diferentes níveis/perfis de acesso para garantir a segurança e a integridade das operações.

---

## 🛠️ Tecnologias Utilizadas

O projeto utiliza as seguintes tecnologias:

- **[HTML5](https://developer.mozilla.org/pt-BR/docs/Web/HTML)** — Estruturação do conteúdo e elementos semânticos das páginas.
- **[CSS3](https://developer.mozilla.org/pt-BR/docs/Web/CSS)** — Estilização, layout e responsividade da interface.
- **[PHP](https://www.php.net/)** — Lógica back-end, processamento de requisições e conexão com o banco de dados.
- **[SQL](https://developer.mozilla.org/pt-BR/docs/Glossary/SQL)** — Modelagem, armazenamento e manipulação dos dados no banco relacional.
- **[Git](https://git-scm.com/) & [GitHub](https://github.com/)** — Controle de versão e hospedagem do código-fonte.

---

## 🚀 Como Executar o Projeto

Por utilizar **PHP** e **SQL**, é necessário um ambiente de servidor local (como [XAMPP](https://www.apachefriends.org/), WAMP ou Laragon) para rodar a aplicação.

1. **Clone este repositório dentro da pasta pública do seu servidor local** (ex.: `htdocs` no XAMPP):
   ```bash
   git clone [https://github.com/seu-usuario/seu-repositorio.git](https://github.com/seu-usuario/seu-repositorio.git)
   ```
2. **Inicie os serviços:**
   - Abra o painel do seu servidor local e inicie o **Apache** e o **MySQL**.
3. **Configure o banco de dados:**
   - Acesse o gerenciador do banco (ex.: `http://localhost/phpmyadmin`), crie o banco de dados do projeto e importe o arquivo `.sql` disponível no repositório.
   - Verifique se as credenciais de conexão (host, usuário, senha e nome do banco) no arquivo de configuração PHP correspondem ao seu ambiente local.
4. **Acesse o sistema no navegador:**
   - Abra o navegador e acesse `http://localhost/seu-repositorio`.
