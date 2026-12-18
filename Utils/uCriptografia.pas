unit uCriptografia;

{$MODE DELPHI}{$H+}

interface

uses
  Windows, SysUtils, md5;

(*
  Utilitarios criptograficos usando Windows CNG (bcrypt.dll), nativo no Windows,
  sem depender de DLLs externas (OpenSSL).
*)
function MascararSegredo(const AValor: string): string;
function CompararTempoConstante(const A, B: RawByteString): Boolean;
function CalcularHmacSha256Bytes(const AChave, AMensagem: RawByteString): TBytes;
function CalcularSha256Hex(const AValor: RawByteString): string;
function CalcularMd5Hex(const AValor: string): string;

(*
  Verificacao de hash de senha.
  O ERP Nortesys armazena a senha da tabela USUARIONEW em MD5 hexadecimal (32 chars).
  Compara em tempo constante sem aceitar senha em texto puro.
*)
function VerificarSenhaHash(const ASenhaInformada, AHashArmazenado: string): Boolean;

implementation

const
  BCRYPT_DLL = 'bcrypt.dll';
  BCRYPT_SHA256_ALGORITHM: PWideChar = 'SHA256';
  BCRYPT_ALG_HANDLE_HMAC_FLAG = $00000008;
  STATUS_SUCCESS = 0;

type
  BCRYPT_ALG_HANDLE = Pointer;
  BCRYPT_HASH_HANDLE = Pointer;
  NTSTATUS = LongInt;

function BCryptOpenAlgorithmProvider(out phAlgorithm: BCRYPT_ALG_HANDLE;
  pszAlgId: PWideChar; pszImplementation: PWideChar; dwFlags: ULONG): NTSTATUS; stdcall;
  external BCRYPT_DLL name 'BCryptOpenAlgorithmProvider';

function BCryptCloseAlgorithmProvider(hAlgorithm: BCRYPT_ALG_HANDLE;
  dwFlags: ULONG): NTSTATUS; stdcall;
  external BCRYPT_DLL name 'BCryptCloseAlgorithmProvider';

function BCryptCreateHash(hAlgorithm: BCRYPT_ALG_HANDLE; out phHash: BCRYPT_HASH_HANDLE;
  pbHashObject: PByte; cbHashObject: ULONG; pbSecret: PByte; cbSecret: ULONG;
  dwFlags: ULONG): NTSTATUS; stdcall;
  external BCRYPT_DLL name 'BCryptCreateHash';

function BCryptHashData(hHash: BCRYPT_HASH_HANDLE; pbInput: PByte;
  cbInput: ULONG; dwFlags: ULONG): NTSTATUS; stdcall;
  external BCRYPT_DLL name 'BCryptHashData';

function BCryptFinishHash(hHash: BCRYPT_HASH_HANDLE; pbOutput: PByte;
  cbOutput: ULONG; dwFlags: ULONG): NTSTATUS; stdcall;
  external BCRYPT_DLL name 'BCryptFinishHash';

function BCryptDestroyHash(hHash: BCRYPT_HASH_HANDLE): NTSTATUS; stdcall;
  external BCRYPT_DLL name 'BCryptDestroyHash';

function MascararSegredo(const AValor: string): string;
begin
  if AValor = '' then
    Result := '(vazio)'
  else
    Result := '***';
end;

function CompararTempoConstante(const A, B: RawByteString): Boolean;
var
  I, Len: Integer;
  Diff: Byte;
begin
  if Length(A) <> Length(B) then
    Exit(False);
  Len := Length(A);
  Diff := 0;
  for I := 1 to Len do
    Diff := Diff or (Byte(A[I]) xor Byte(B[I]));
  Result := Diff = 0;
end;

function CalcularHmacSha256Bytes(const AChave, AMensagem: RawByteString): TBytes;
var
  Alg: BCRYPT_ALG_HANDLE;
  Hash: BCRYPT_HASH_HANDLE;
  Status: NTSTATUS;
  KeyPtr, MsgPtr: PByte;
begin
  // Inicializa explicitamente o array dinamico de retorno antes de SetLength
  Result := nil;
  SetLength(Result, 32);
  Alg := nil;
  Hash := nil;
  Status := BCryptOpenAlgorithmProvider(Alg, BCRYPT_SHA256_ALGORITHM, nil, BCRYPT_ALG_HANDLE_HMAC_FLAG);
  if Status <> STATUS_SUCCESS then
    raise Exception.CreateFmt('Falha ao inicializar provedor HMAC-SHA256 (0x%x).', [Status]);
  try
    if Length(AChave) > 0 then
      KeyPtr := PByte(@AChave[1])
    else
      KeyPtr := nil;

    Status := BCryptCreateHash(Alg, Hash, nil, 0, KeyPtr, Length(AChave), 0);
    if Status <> STATUS_SUCCESS then
      raise Exception.CreateFmt('Falha ao criar hash HMAC-SHA256 (0x%x).', [Status]);
    try
      if Length(AMensagem) > 0 then
      begin
        MsgPtr := PByte(@AMensagem[1]);
        Status := BCryptHashData(Hash, MsgPtr, Length(AMensagem), 0);
        if Status <> STATUS_SUCCESS then
          raise Exception.CreateFmt('Falha ao processar dados HMAC-SHA256 (0x%x).', [Status]);
      end;

      Status := BCryptFinishHash(Hash, @Result[0], 32, 0);
      if Status <> STATUS_SUCCESS then
        raise Exception.CreateFmt('Falha ao finalizar HMAC-SHA256 (0x%x).', [Status]);
    finally
      BCryptDestroyHash(Hash);
    end;
  finally
    BCryptCloseAlgorithmProvider(Alg, 0);
  end;
end;

function CalcularSha256Hex(const AValor: RawByteString): string;
var
  Alg: BCRYPT_ALG_HANDLE;
  Hash: BCRYPT_HASH_HANDLE;
  Status: NTSTATUS;
  Digest: array[0..31] of Byte;
  I: Integer;
begin
  Result := '';
  Alg := nil;
  Hash := nil;
  Status := BCryptOpenAlgorithmProvider(Alg, BCRYPT_SHA256_ALGORITHM, nil, 0);
  if Status <> STATUS_SUCCESS then
    raise Exception.CreateFmt('Falha ao inicializar provedor SHA-256 (0x%x).', [Status]);
  try
    Status := BCryptCreateHash(Alg, Hash, nil, 0, nil, 0, 0);
    if Status <> STATUS_SUCCESS then
      raise Exception.CreateFmt('Falha ao criar hash SHA-256 (0x%x).', [Status]);
    try
      if Length(AValor) > 0 then
      begin
        Status := BCryptHashData(Hash, PByte(@AValor[1]), Length(AValor), 0);
        if Status <> STATUS_SUCCESS then
          raise Exception.CreateFmt('Falha ao processar dados SHA-256 (0x%x).', [Status]);
      end;
      Status := BCryptFinishHash(Hash, @Digest[0], 32, 0);
      if Status <> STATUS_SUCCESS then
        raise Exception.CreateFmt('Falha ao finalizar SHA-256 (0x%x).', [Status]);
      for I := 0 to 31 do
        Result := Result + LowerCase(IntToHex(Digest[I], 2));
    finally
      BCryptDestroyHash(Hash);
    end;
  finally
    BCryptCloseAlgorithmProvider(Alg, 0);
  end;
end;

function CalcularMd5Hex(const AValor: string): string;
begin
  Result := LowerCase(MD5Print(MD5String(AValor)));
end;

function VerificarSenhaHash(const ASenhaInformada, AHashArmazenado: string): Boolean;
var
  HashCalc, HashNorm: string;
begin
  Result := False;
  if (ASenhaInformada = '') or (Trim(AHashArmazenado) = '') then
    Exit;

  HashNorm := LowerCase(Trim(AHashArmazenado));
  if Length(HashNorm) = 32 then
  begin
    // Padrao MD5 utilizado pela tabela USUARIONEW do ERP Nortesys
    HashCalc := CalcularMd5Hex(ASenhaInformada);
    Result := CompararTempoConstante(RawByteString(HashCalc), RawByteString(HashNorm));
  end
  else if Length(HashNorm) = 64 then
  begin
    HashCalc := CalcularSha256Hex(UTF8Encode(ASenhaInformada));
    Result := CompararTempoConstante(RawByteString(HashCalc), RawByteString(HashNorm));
  end;
end;

end.
