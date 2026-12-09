import 'package:flutter/foundation.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/src/core/pais/pais_model.dart';
import 'package:iveco_find/src/core/pais/pais_repository.dart';
import 'package:iveco_find/src/core/services/i_local_storage.dart';
import 'package:iveco_find/src/shared/enums/local_storage_keys.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

/// Fonte única do país da sessão (no molde do `LocaleController`).
///
/// - [current]: país escolhido nesta sessão; é o que vai no `X-Pais`.
/// - Última escolha: gravada em `LocalStorageKeys.pais` (separada do idioma);
///   sobrevive ao logout e só serve para pré-marcar a tela de escolha.
/// - [paises]: lista de `GET /paises`; um código salvo fora dela não vale.
class PaisController extends ChangeNotifier {
  final LocalStorage storage;
  final PaisRepository repository;

  /// Descarta tudo que veio da API no país anterior (ver `Injections`).
  /// Chamado ao entrar num país diferente do último aplicado nesta execução
  /// (Configurações ou logout/login), antes de aplicar o novo.
  final Future<void> Function()? onSwitch;

  PaisController({
    required this.storage,
    required this.repository,
    this.onSwitch,
  });

  String? _savedCode;
  PaisModel? _current;
  List<PaisModel> _paises = const [];
  bool _isLoading = false;
  Failure? _failure;
  int _generation = 0;

  /// Último país aplicado nesta execução do app (não volta a `null` no logout):
  /// entrar num país diferente dele descarta os dados do anterior.
  String? _lastApplied;

  PaisModel? get current => _current;

  /// Código enviado no `X-Pais`; `null` enquanto não há país escolhido.
  String? get codigo => _current?.codigo;

  List<PaisModel> get paises => _paises;

  bool get isLoading => _isLoading;

  /// Falha do último `GET /paises` (`null` se deu certo).
  Failure? get failure => _failure;

  /// Muda a cada troca de país: a Home é recriada com os dados do novo país.
  int get generation => _generation;

  /// Última escolha, só se ela vier em [paises] (senão não pré-marca nada).
  PaisModel? get saved => _find(_savedCode);

  /// Lê a última escolha gravada. Não chama a API nem escolhe o país da sessão.
  Future<void> load() async {
    try {
      _savedCode = await storage.getString(LocalStorageKeys.pais.name());
    } catch (_) {
      _savedCode = null;
    }
    notifyListeners();
  }

  /// Carrega os países de `GET /paises`. `false` se falhou ([failure]).
  Future<bool> loadPaises() async {
    _isLoading = true;
    _failure = null;
    notifyListeners();
    final result = await repository.getPaises();
    final ok = result.fold(
      (l) {
        _failure = l;
        return false;
      },
      (r) {
        _paises = List.unmodifiable(r);
        // País da sessão que deixou de vir na lista não vale mais.
        if (_current != null) _current = _find(_current!.codigo);
        return true;
      },
    );
    _isLoading = false;
    notifyListeners();
    return ok;
  }

  /// Reabertura com sessão salva: entra direto no país salvo se ele for válido.
  /// `false` quando não há país salvo válido (ou `/paises` falhou): a tela de
  /// escolha tem de aparecer.
  Future<bool> restore() async {
    if (_savedCode == null) await load();
    if (_savedCode == null) return false;
    if (!await loadPaises()) return false;
    final saved = this.saved;
    if (saved == null) return false;
    await _apply(saved);
    notifyListeners();
    return true;
  }

  /// Escolhe o país da sessão e grava a escolha. Se a gravação falhar, a
  /// escolha vale mesmo assim (só a persistência é perdida).
  /// Entrar num país diferente do último aplicado descarta os dados dele.
  Future<void> select(PaisModel value) async {
    await _apply(value);
    _savedCode = value.codigo;
    notifyListeners();
    try {
      await storage.setString(LocalStorageKeys.pais.name(), value.codigo);
    } catch (_) {
      // A escolha já foi aplicada; só a persistência foi perdida.
    }
  }

  /// Troca de país sem novo login: descarta os dados do país anterior
  /// ([onSwitch]) e aplica o novo. Mesmo país: nada muda.
  Future<void> switchTo(PaisModel value) async {
    if (value.codigo == codigo) return;
    await select(value);
  }

  /// Aplica o país da sessão; se ele difere do último aplicado nesta execução,
  /// descarta antes os dados do anterior ([onSwitch]) e recria a Home
  /// ([generation]). A primeira escolha não descarta nada.
  Future<void> _apply(PaisModel value) async {
    final last = _lastApplied;
    if (last != null && last != value.codigo) {
      await onSwitch?.call();
      _generation++;
    }
    _lastApplied = value.codigo;
    _current = value;
  }

  /// Fim da sessão (logout ou sessão expirada): sai do país, mas mantém a
  /// última escolha gravada para pré-marcar a próxima entrada.
  void clearSession() {
    if (_current == null) return;
    _current = null;
    notifyListeners();
  }

  PaisModel? _find(String? code) {
    if (code == null) return null;
    for (final item in _paises) {
      if (item.codigo == code) return item;
    }
    return null;
  }
}

/// País da sessão, via GetIt; `null` sem país escolhido ou sem o controller
/// registrado.
PaisModel? currentPais() => GetIt.instance.isRegistered<PaisController>()
    ? GetIt.instance.get<PaisController>().current
    : null;
