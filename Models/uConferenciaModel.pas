unit uConferenciaModel;

{$MODE DELPHI}{$H+}

interface

type
  (* Modelo base de conferencia. TODO: Mapear campos reais conforme especificacao. *)
  TConferenciaModel = class
  private
    FId: Integer;
    FNumeroNota: string;
    FStatus: string;
  public
    property Id: Integer read FId write FId;
    property NumeroNota: string read FNumeroNota write FNumeroNota;
    property Status: string read FStatus write FStatus;
  end;

implementation

end.
