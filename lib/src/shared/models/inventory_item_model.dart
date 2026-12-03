import 'package:iveco_find/src/shared/enums/inventory_status.dart';
import 'package:iveco_find/src/shared/models/ref_model.dart';

/// Kit de um item do Inventário (id, Código Interno e nome).
class InventoryKitRef {
  final String id;
  final String codigoInterno;
  final String nome;

  InventoryKitRef({
    required this.id,
    required this.codigoInterno,
    required this.nome,
  });

  factory InventoryKitRef.fromJson(Map<String, dynamic> json) {
    return InventoryKitRef(
      id: json['id'] as String,
      codigoInterno: json['codigoInterno'] as String,
      nome: json['nome'] as String,
    );
  }
}

/// Linha do Inventário (`ItemInventario` da API).
class InventoryItemModel {
  final String ativoId;
  final String codigoInterno;
  final String nome;
  final String? patrimonio;
  final bool ehKit;
  final InventoryKitRef? kit;

  /// Localidade e Setor esperados (na abertura ou, fora da lista, na marcação).
  final RefModel localidade;
  final RefModel setor;

  /// Não estava na lista da abertura (Ativo criado depois); desmarcar remove a linha.
  final bool foraDaLista;
  final InventoryItemSituation situacao;

  /// Onde foi encontrado; `null` se não marcado.
  final RefModel? localidadeEncontrada;
  final RefModel? setorEncontrado;
  final RefModel? encontradoPor;
  final DateTime? encontradoEm;
  final InventoryDivergence? divergencia;

  InventoryItemModel({
    required this.ativoId,
    required this.codigoInterno,
    required this.nome,
    required this.patrimonio,
    required this.ehKit,
    required this.kit,
    required this.localidade,
    required this.setor,
    required this.foraDaLista,
    required this.situacao,
    required this.localidadeEncontrada,
    required this.setorEncontrado,
    required this.encontradoPor,
    required this.encontradoEm,
    required this.divergencia,
  });

  bool get isFound => encontradoEm != null;

  /// Marcado em Setor diferente do esperado.
  bool get isOutOfPlace => situacao == InventoryItemSituation.foraDoLugar;

  /// O mesmo item sem a marcação (resposta do DELETE, que não tem corpo).
  InventoryItemModel unmarked() => InventoryItemModel(
    ativoId: ativoId,
    codigoInterno: codigoInterno,
    nome: nome,
    patrimonio: patrimonio,
    ehKit: ehKit,
    kit: kit,
    localidade: localidade,
    setor: setor,
    foraDaLista: foraDaLista,
    situacao: InventoryItemSituation.pendente,
    localidadeEncontrada: null,
    setorEncontrado: null,
    encontradoPor: null,
    encontradoEm: null,
    divergencia: null,
  );

  static RefModel? _ref(Object? json) =>
      json == null ? null : RefModel.fromJson(json as Map<String, dynamic>);

  factory InventoryItemModel.fromJson(Map<String, dynamic> json) {
    return InventoryItemModel(
      ativoId: json['ativoId'] as String,
      codigoInterno: json['codigoInterno'] as String,
      nome: json['nome'] as String,
      patrimonio: json['patrimonio'] as String?,
      ehKit: json['ehKit'] as bool,
      kit: json['kit'] != null ? InventoryKitRef.fromJson(json['kit']) : null,
      localidade: RefModel.fromJson(json['localidade']),
      setor: RefModel.fromJson(json['setor']),
      foraDaLista: json['foraDaLista'] as bool,
      situacao: InventoryItemSituation.fromValue(json['situacao'] as String),
      localidadeEncontrada: _ref(json['localidadeEncontrada']),
      setorEncontrado: _ref(json['setorEncontrado']),
      encontradoPor: _ref(json['encontradoPor']),
      encontradoEm: json['encontradoEm'] != null
          ? DateTime.parse(json['encontradoEm'] as String)
          : null,
      divergencia: InventoryDivergence.fromValue(
        json['divergencia'] as String?,
      ),
    );
  }
}
