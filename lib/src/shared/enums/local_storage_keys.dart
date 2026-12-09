enum LocalStorageKeys {
  auth,

  /// Idioma escolhido em Configurações (`pt_BR` ou `es`). Só local; o logout não apaga.
  locale,

  /// Código do último país escolhido (`BR`, `AR`). Só local; o logout não apaga.
  pais;

  String name() {
    switch (this) {
      case LocalStorageKeys.auth:
        return 'auth';
      case LocalStorageKeys.locale:
        return 'locale';
      case LocalStorageKeys.pais:
        return 'pais';
    }
  }
}
