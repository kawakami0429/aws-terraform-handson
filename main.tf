provider "aws" {
  region = "ap-northeast-1" # 東京リージョン
}

# 1. 無料対象の最新のWindows Server AMIを自動取得
data "aws_ami" "windows_latest" {
  most_recent = true
  owners      = ["amazon"]

filter {
    name   = "name"
    # 2025から2022に変更し、古い起動モード(BIOS)をサポートしているイメージを指定
    values = ["Windows_Server-2022-English-Full-Base-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# 2. EC2インスタンスの定義
resource "aws_instance" "windows_free" {
  ami           = data.aws_ami.windows_latest.id
  instance_type = "t2.micro" # 無料枠対象（リージョンによっては t3.micro も可）

  # 同一ファイル内で自動生成しているキーペアの名前を動的に参照する
  key_name = aws_key_pair.windows_keypair.key_name 

  # 3. 無料枠の上限である「30GB」にストレージを制限
  root_block_device {
    volume_size           = 30 # 必ず30以下にする
    volume_type           = "gp3"
    delete_on_termination = true # インスタンス削除時にディスクも一緒に消す（課金残りを防ぐ）
  }

  tags = {
    Name = "Windows-Free-Tier"
  }
}

# --- キーペアの自動生成に必要な設定を追加 ---

# 1. 秘密鍵の生成
resource "tls_private_key" "windows_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

# 2. 生成したパブリックキーをAWSに登録
resource "aws_key_pair" "windows_keypair" {
  key_name   = "windows-terraform-key"
  public_key = tls_private_key.windows_key.public_key_openssh
}

# 3. 秘密鍵（PEM）を手元のWSL環境に自動ダウンロード
resource "local_file" "private_key_pem" {
  filename        = "${path.module}/windows-terraform-key.pem"
  content         = tls_private_key.windows_key.private_key_pem
  file_permission = "0600"
}
# --- 2台目のWindows Server（ドメイン参加テスト用クライアント）を追加 ---
resource "aws_instance" "windows_client" {
  ami           = data.aws_ami.windows_latest.id
  instance_type = "t2.micro" # 無料枠対象

  # 1台目と同じキーペアを使い回す
  key_name = aws_key_pair.windows_keypair.key_name 

  root_block_device {
    volume_size           = 30 # 無料枠の上限
    volume_type           = "gp3"
    delete_on_termination = true
  }

  tags = {
    Name = "Windows-Client-PC"
  }
}