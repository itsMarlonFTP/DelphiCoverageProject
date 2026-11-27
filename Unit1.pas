
unit Unit1;

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  Calculadora;

type
  [TestFixture]
  TTestCalculadora = class
  private
    FCalculadora: TCalculadora;
  public
    [Setup]
    procedure Setup;

    [TearDown]
    procedure TearDown;

    [Test]
    procedure TestSumar;

    [Test]
    procedure TestRestar;

    [Test]
    procedure TestMultiplicar;

    [Test]
    procedure TestDividir;

    [Test]
    procedure TestDividirEntreCero;

    [Test]
    procedure TestCalcularTotalPedidoBasico;
  end;

implementation

procedure TTestCalculadora.Setup;
begin
  FCalculadora := TCalculadora.Create;
end;

procedure TTestCalculadora.TearDown;
begin
  FCalculadora.Free;
end;

procedure TTestCalculadora.TestSumar;
begin
  Assert.AreEqual(10, FCalculadora.Sumar(5, 5));
end;

procedure TTestCalculadora.TestRestar;
begin
  Assert.AreEqual(5, FCalculadora.Restar(10, 5));
end;

procedure TTestCalculadora.TestMultiplicar;
begin
  Assert.AreEqual(25, FCalculadora.Multiplicar(5, 5));
end;

procedure TTestCalculadora.TestDividir;
begin
  Assert.AreEqual(2.0, FCalculadora.Dividir(10, 5), 0.001);
end;

procedure TTestCalculadora.TestDividirEntreCero;
var
  ExcepcionCapturada: Boolean;
begin
  ExcepcionCapturada := False;

  try
    FCalculadora.Dividir(10, 0);
  except
    on E: Exception do
      ExcepcionCapturada := True;
  end;

  Assert.IsTrue(
    ExcepcionCapturada,
    'Se esperaba una excepcion al dividir entre cero'
  );
end;

procedure TTestCalculadora.TestCalcularTotalPedidoBasico;
begin
  Assert.AreEqual(225.0,
    FCalculadora.CalcularTotalPedido(200, 0, False, 1, False), 0.001);
end;

initialization
  TDUnitX.RegisterTestFixture(TTestCalculadora);

end.
