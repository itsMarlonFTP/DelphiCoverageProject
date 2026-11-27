unit Calculadora;

interface

uses
  System.SysUtils;

type
  TCalculadora = class
  public
    function Sumar(A, B: Integer): Integer;
    function Restar(A, B: Integer): Integer;
    function Multiplicar(A, B: Integer): Integer;
    function Dividir(A, B: Integer): Double;
    function CalcularTotalPedido(AImporte: Double; ADescuentoPorcentaje: Integer;
      AEsSocio: Boolean; ACodigoEntrega: Integer; ACuponValido: Boolean): Double;
  end;

implementation

function TCalculadora.Sumar(A, B: Integer): Integer;
begin
  Result := A + B;
end;

function TCalculadora.Restar(A, B: Integer): Integer;
begin
  Result := A - B;
end;

function TCalculadora.Multiplicar(A, B: Integer): Integer;
begin
  Result := A * B;
end;

function TCalculadora.Dividir(A, B: Integer): Double;
begin
  if B = 0 then
    raise Exception.Create('No se puede dividir entre cero');

  Result := A / B;
end;

function TCalculadora.CalcularTotalPedido(AImporte: Double;
  ADescuentoPorcentaje: Integer; AEsSocio: Boolean; ACodigoEntrega: Integer;
  ACuponValido: Boolean): Double;
var
  Subtotal: Double;
  CostoEntrega: Double;
begin
  if AImporte < 0 then
    raise Exception.Create('El importe no puede ser negativo');

  if (ADescuentoPorcentaje < 0) or (ADescuentoPorcentaje > 100) then
    raise Exception.Create('El descuento debe estar entre 0 y 100');

  if (ACodigoEntrega < 0) or (ACodigoEntrega > 2) then
    raise Exception.Create('El codigo de entrega no es valido');

  Subtotal := AImporte;
  if ADescuentoPorcentaje > 0 then
    Subtotal := Subtotal * (1 - ADescuentoPorcentaje / 100);

  if AEsSocio then
    Subtotal := Subtotal * 0.95;

  if ACuponValido then
  begin
    if Subtotal >= 100 then
      Subtotal := Subtotal * 0.90
    else
      Subtotal := Subtotal * 0.95;
  end;

  case ACodigoEntrega of
    0:
      if Subtotal >= 500 then
        CostoEntrega := 0
      else
        CostoEntrega := 15;
    1:
      if AEsSocio then
        CostoEntrega := 10
      else
        CostoEntrega := 25;
    2:
      if AEsSocio then
        CostoEntrega := 20
      else
        CostoEntrega := 40;
  else
    CostoEntrega := 0;
  end;

  if Subtotal = 0 then
    CostoEntrega := 0;

  Result := Subtotal + CostoEntrega;
end;

end.
