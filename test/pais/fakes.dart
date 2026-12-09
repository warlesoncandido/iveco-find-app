import 'package:dartz/dartz.dart';
import 'package:iveco_find/src/core/pais/pais_model.dart';
import 'package:iveco_find/src/core/pais/pais_repository.dart';
import 'package:iveco_find/src/core/services/dio_client.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

const brasil = PaisModel(
  codigo: 'BR',
  nome: 'Brasil',
  moedaPadrao: 'BRL',
  documentoFiscal: 'CNPJ',
);

const argentina = PaisModel(
  codigo: 'AR',
  nome: 'Argentina',
  moedaPadrao: 'ARS',
  documentoFiscal: 'CUIT',
);

/// `GET /paises` falso: devolve [paises] ou, com [failure], falha.
class FakePaisRepository implements PaisRepository {
  List<PaisModel> paises;
  Failure? failure;
  int calls = 0;

  FakePaisRepository({this.paises = const [brasil, argentina], this.failure});

  @override
  ClientDio get dio => throw UnimplementedError();

  @override
  Future<Either<Failure, List<PaisModel>>> getPaises() async {
    calls++;
    final f = failure;
    if (f != null) return Left(f);
    return Right(paises);
  }
}
