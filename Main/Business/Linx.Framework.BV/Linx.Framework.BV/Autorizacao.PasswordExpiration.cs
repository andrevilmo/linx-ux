using System;

namespace Linx.Framework.BV.Autorizacao
{
    /// <summary>
    /// One rule for an expired password: not Windows authentication, and
    /// DataExpiracaoSenha is already due. Matches Application Session["Expiracao"].
    /// </summary>
    public static class PasswordExpiration
    {
        public const string ExpiredCode = "ERRAUT024";

        public const string ExpiredMessage = "A senha está vencida. Altere a senha para continuar.";

        public static bool IsExpired(bool autenticacaoWindows, DateTime dataExpiracaoSenha)
        {
            if (autenticacaoWindows)
                return false;

            return DateTime.Now >= dataExpiracaoSenha;
        }

        public static string ExpiredError()
        {
            return ExpiredCode + " - " + ExpiredMessage;
        }
    }
}
