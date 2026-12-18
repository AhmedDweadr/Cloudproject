#!/usr/bin/env bash
# SOMRS: build the whole AWS stack from scratch (Learner Lab, us-east-1).
# Usage: SSH_CIDR=1.2.3.4/32 scripts/aws_provision.sh
set -euo pipefail
export AWS_DEFAULT_REGION=us-east-1
AZ=us-east-1a
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
BUCKET=${BUCKET:-somrs-$ACCOUNT-reports}
SSH_CIDR=${SSH_CIDR:?set SSH_CIDR, e.g. 1.2.3.4/32}
OUT=$(dirname "$0")/aws_resources.env
tag() { echo "ResourceType=$1,Tags=[{Key=Name,Value=$2}]"; }

echo "== VPC"
VPC=$(aws ec2 create-vpc --cidr-block 10.0.0.0/16 --tag-specifications "$(tag vpc somrs-vpc)" --query Vpc.VpcId --output text)
aws ec2 modify-vpc-attribute --vpc-id $VPC --enable-dns-hostnames

echo "== Subnets"
PUB=$(aws ec2 create-subnet --vpc-id $VPC --cidr-block 10.0.1.0/24 --availability-zone $AZ --tag-specifications "$(tag subnet somrs-public)" --query Subnet.SubnetId --output text)
PRIV=$(aws ec2 create-subnet --vpc-id $VPC --cidr-block 10.0.2.0/24 --availability-zone $AZ --tag-specifications "$(tag subnet somrs-private)" --query Subnet.SubnetId --output text)
aws ec2 modify-subnet-attribute --subnet-id $PUB --map-public-ip-on-launch

echo "== Internet gateway + routes"
IGW=$(aws ec2 create-internet-gateway --tag-specifications "$(tag internet-gateway somrs-igw)" --query InternetGateway.InternetGatewayId --output text)
aws ec2 attach-internet-gateway --internet-gateway-id $IGW --vpc-id $VPC
PUBRT=$(aws ec2 create-route-table --vpc-id $VPC --tag-specifications "$(tag route-table somrs-public-rt)" --query RouteTable.RouteTableId --output text)
PRIVRT=$(aws ec2 create-route-table --vpc-id $VPC --tag-specifications "$(tag route-table somrs-private-rt)" --query RouteTable.RouteTableId --output text)
aws ec2 create-route --route-table-id $PUBRT --destination-cidr-block 0.0.0.0/0 --gateway-id $IGW >/dev/null
aws ec2 associate-route-table --route-table-id $PUBRT --subnet-id $PUB >/dev/null
aws ec2 associate-route-table --route-table-id $PRIVRT --subnet-id $PRIV >/dev/null

echo "== S3 gateway endpoint"
VPCE=$(aws ec2 create-vpc-endpoint --vpc-id $VPC --service-name com.amazonaws.us-east-1.s3 --vpc-endpoint-type Gateway \
  --route-table-ids $PUBRT $PRIVRT --tag-specifications "$(tag vpc-endpoint somrs-s3-endpoint)" --query VpcEndpoint.VpcEndpointId --output text)

echo "== Security group"
SG=$(aws ec2 create-security-group --group-name somrs-web-sg --description "SOMRS web: 443 public, 22 team only" --vpc-id $VPC \
  --tag-specifications "$(tag security-group somrs-web-sg)" --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id $SG --ip-permissions \
  "IpProtocol=tcp,FromPort=443,ToPort=443,IpRanges=[{CidrIp=0.0.0.0/0,Description=HTTPS}]" \
  "IpProtocol=tcp,FromPort=22,ToPort=22,IpRanges=[{CidrIp=$SSH_CIDR,Description=SSH-team}]" >/dev/null

echo "== S3 bucket $BUCKET"
aws s3api create-bucket --bucket $BUCKET >/dev/null
aws s3api put-public-access-block --bucket $BUCKET --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-versioning --bucket $BUCKET --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket $BUCKET --server-side-encryption-configuration \
  '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-bucket-policy --bucket $BUCKET --policy "{\"Version\":\"2012-10-17\",\"Statement\":[{\"Sid\":\"DenyInsecureTransport\",\"Effect\":\"Deny\",\"Principal\":\"*\",\"Action\":\"s3:*\",\"Resource\":[\"arn:aws:s3:::$BUCKET\",\"arn:aws:s3:::$BUCKET/*\"],\"Condition\":{\"Bool\":{\"aws:SecureTransport\":\"false\"}}}]}"
aws s3api put-object --bucket $BUCKET --key reports/ >/dev/null
aws s3api put-object --bucket $BUCKET --key backups/ >/dev/null

echo "== EC2"
AMI=$(aws ssm get-parameter --name /aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64 --query Parameter.Value --output text)
INST=$(aws ec2 run-instances --image-id $AMI --instance-type t3.small --key-name vockey \
  --subnet-id $PUB --security-group-ids $SG --iam-instance-profile Name=LabInstanceProfile \
  --metadata-options HttpTokens=required,HttpPutResponseHopLimit=2,HttpEndpoint=enabled \
  --block-device-mappings 'DeviceName=/dev/xvda,Ebs={VolumeSize=8,VolumeType=gp3}' 'DeviceName=/dev/sdf,Ebs={VolumeSize=10,VolumeType=gp3}' \
  --tag-specifications "$(tag instance somrs-server)" "$(tag volume somrs-volume)" --query 'Instances[0].InstanceId' --output text)
aws ec2 wait instance-running --instance-ids $INST
IP=$(aws ec2 describe-instances --instance-ids $INST --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)

cat > "$OUT" <<EOT
VPC=$VPC
PUB=$PUB
PRIV=$PRIV
IGW=$IGW
PUBRT=$PUBRT
PRIVRT=$PRIVRT
VPCE=$VPCE
SG=$SG
BUCKET=$BUCKET
INSTANCE=$INST
PUBLIC_IP=$IP
EOT
echo; cat "$OUT"
