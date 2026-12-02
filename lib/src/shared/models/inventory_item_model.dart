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

  /// Setor na abertura (esperado) ou na marcação (fora do lugar).
  final RefModel setor;
  final bool foraDoLugar;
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
    required this.setor,
    required this.foraDoLugar,
    required this.encontradoPor,
    required this.encontradoEm,
    required this.divergencia,
  });

  bool get isFound => encontradoEm != null;

  /// Filtro local: código interno, patrimônio ou nome, sem caixa.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return codigoInterno.toLowerCase().contains(q) ||
        (patrimonio?.toLowerCase().contains(q) ?? false) ||
        nome.toLowerCase().contains(q);
  }

  factory InventoryItemModel.fromJson(Map<String, dynamic> json) {
    return InventoryItemModel(
      ativoId: json['ativoId'] as String,
      codigoInterno: json['codigoInterno'] as String,
      nome: json['nome'] as String,
      patrimonio: json['patrimonio'] as String?,
      ehKit: json['ehKit'] as bool,
      kit: json['kit'] != null ? InventoryKitRef.fromJson(json['kit']) : null,
      setor: RefModel.fromJson(json['setor']),
      foraDoLugar: json['foraDoLugar'] as bool,
      encontradoPor: json['encontradoPor'] != null
          ? RefModel.fromJson(json['encontradoPor'])
          : null,
      encontradoEm: json['encontradoEm'] != null
          ? DateTime.parse(json['encontradoEm'] as String)
          : null,
      divergencia: InventoryDivergence.fromValue(
        json['divergencia'] as String?,
      ),
    );
  }
}
