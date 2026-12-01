using System;
using System.Collections.Generic;
using System.Net;
using System.Web;
using Linx.Portal.Models;
using Newtonsoft.Json;
using RestSharp;

namespace Linx.Portal
{
    internal static class PortalRedirectGuard
    {
        public const string DeniedMessage = "Destino não permitido.";
        public const string SessionAllowedUrls = "PortalAllowedApplicationUrls";

        public static void RememberApplicationUrls(HttpSessionStateBase session, IEnumerable<LoggedUser> users)
        {
            if (session == null)
                return;

            List<string> urls = new List<string>();
            if (users != null)
            {
                foreach (LoggedUser user in users)
                {
                    if (user != null && !string.IsNullOrWhiteSpace(user.Url))
                        urls.Add(user.Url.Trim());
                }
            }

            session[SessionAllowedUrls] = urls;
        }

        public static bool IsAllowedForUser(string destinationUrl, string userName, HttpRequestBase request, HttpSessionStateBase session)
        {
            List<string> allowed = new List<string>();
            try
            {
                allowed.Add(Utils.GetPortalUrl());
            }
            catch
            {
            }

            if (session != null)
            {
                IEnumerable<string> remembered = session[SessionAllowedUrls] as IEnumerable<string>;
                if (remembered != null)
                    allowed.AddRange(remembered);
            }

            bool acessoLocal = request != null && request.IsLocal;
            allowed.AddRange(LoadApplicationUrls(userName, acessoLocal));

            string requestHost = null;
            if (request != null && request.Url != null)
                requestHost = request.Url.Host;

            return IsAllowedDestination(destinationUrl, allowed, requestHost);
        }

        public static bool IsAllowedDestination(string destinationUrl, IEnumerable<string> allowedAbsoluteUrls, string requestHost)
        {
            if (string.IsNullOrWhiteSpace(destinationUrl))
                return false;

            string trimmed = destinationUrl.Trim();
            if (HasUnsafeCharacter(trimmed))
                return false;
            if (trimmed.StartsWith("//", StringComparison.Ordinal) || trimmed.StartsWith("\\\\", StringComparison.Ordinal))
                return false;

            // Caminho no próprio Portal. Vale antes do Uri: no Windows isto é relativo; em outros runtimes vira file://.
            if (trimmed.StartsWith("/", StringComparison.Ordinal))
                return true;

            Uri uri;
            if (!Uri.TryCreate(trimmed, UriKind.Absolute, out uri))
                return false;

            if (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps)
                return false;
            if (!string.IsNullOrEmpty(uri.UserInfo))
                return false;

            string host = uri.IdnHost;
            if (string.IsNullOrEmpty(host) || Uri.CheckHostName(host) == UriHostNameType.Unknown)
                return false;

            if (!string.IsNullOrEmpty(requestHost) && host.Equals(requestHost, StringComparison.OrdinalIgnoreCase))
                return true;

            if (allowedAbsoluteUrls == null)
                return false;

            foreach (string candidate in allowedAbsoluteUrls)
            {
                string candidateHost;
                if (TryGetHttpHost(candidate, out candidateHost) && host.Equals(candidateHost, StringComparison.OrdinalIgnoreCase))
                    return true;
            }

            return false;
        }

        private static bool HasUnsafeCharacter(string value)
        {
            foreach (char c in value)
            {
                if (c < 32 || c == '\\' || c == '@')
                    return true;
            }
            return false;
        }

        private static bool TryGetHttpHost(string url, out string host)
        {
            host = null;
            if (string.IsNullOrWhiteSpace(url))
                return false;

            Uri uri;
            if (!Uri.TryCreate(url.Trim(), UriKind.Absolute, out uri))
                return false;
            if (uri.Scheme != Uri.UriSchemeHttp && uri.Scheme != Uri.UriSchemeHttps)
                return false;
            if (!string.IsNullOrEmpty(uri.UserInfo))
                return false;

            host = uri.IdnHost;
            return !string.IsNullOrEmpty(host) && Uri.CheckHostName(host) != UriHostNameType.Unknown;
        }

        private static IEnumerable<string> LoadApplicationUrls(string userName, bool acessoLocal)
        {
            List<string> urls = new List<string>();
            if (string.IsNullOrWhiteSpace(userName))
                return urls;

            try
            {
                Linx.Security.Cryptography crypto = new Linx.Security.Cryptography();
                RestClient client = new RestClient(Utils.GetServiceUrl());
                RestRequest request = new RestRequest("LinxFrameworkUsuarioAutorizacao/PortalUserAccess", Method.POST);
                request.RequestFormat = DataFormat.Json;
                request.Timeout = 15000;
                request.AddBody(new { NomeAutenticacao = userName, AcessoLocal = acessoLocal, Parametros = crypto.Encrypt("") });

                IRestResponse result = client.Post(request);
                if (result == null || result.StatusCode != HttpStatusCode.OK || string.IsNullOrEmpty(result.Content))
                    return urls;

                LoggedUser[] users = JsonConvert.DeserializeObject<LoggedUser[]>(result.Content);
                if (users == null)
                    return urls;

                foreach (LoggedUser user in users)
                {
                    if (user != null && !string.IsNullOrWhiteSpace(user.Url))
                        urls.Add(user.Url.Trim());
                }
            }
            catch
            {
            }

            return urls;
        }
    }
}
