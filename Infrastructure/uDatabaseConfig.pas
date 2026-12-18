unit uDatabaseConfig;

{$MODE DELPHI}{$H+}

interface

type
  TDatabaseConfig = record
    Host: string;
    Porta: Integer;
    Database: string;
    Usuario: string;
    Senha: string;
    Protocolo: string;
  end;

implementation

end.
