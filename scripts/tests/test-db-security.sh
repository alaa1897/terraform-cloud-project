#!/usr/bin/env bash
# TEST "Sécurité DB": RDS is not reachable from the Internet (but is from the cluster).
source "$(dirname "$0")/../lib.sh"
out="$EVIDENCE_DIR/test-db-security-$ENV.txt"
{
  id="$(tf_out db_identifier)"
  banner "Database exposure test — $(date "+%Y-%m-%d %H:%M:%S %Z")"
  aws rds describe-db-instances --db-instance-identifier "$id" \
    --query 'DBInstances[0].{Endpoint:Endpoint.Address,Port:Endpoint.Port,PubliclyAccessible:PubliclyAccessible,Encrypted:StorageEncrypted,MultiAZ:MultiAZ,SecurityGroups:VpcSecurityGroups[].VpcSecurityGroupId}' \
    --output table
  host=$(aws rds describe-db-instances --db-instance-identifier "$id" --query 'DBInstances[0].Endpoint.Address' --output text)

  echo "DNS resolution from the Internet (private address expected):"
  python3 -c "import socket,sys; print(socket.gethostbyname(sys.argv[1]))" "$host" || true

  echo "TCP connection attempt from this machine (Internet) to $host:5432, 8 s timeout:"
  if python3 -c "import socket,sys; s=socket.create_connection((sys.argv[1],5432),timeout=8)" "$host" 2>/dev/null; then
    echo "  CONNECTED  -> exposed!"; echo "RESULT: FAIL"; exit 1
  else
    echo "  refused / timed out -> not reachable from the Internet"
  fi

  echo "Security group rules of the database (only the nodes SG on 5432):"
  sg=$(aws rds describe-db-instances --db-instance-identifier "$id" --query 'DBInstances[0].VpcSecurityGroups[0].VpcSecurityGroupId' --output text)
  aws ec2 describe-security-group-rules --filters "Name=group-id,Values=$sg" \
    --query 'SecurityGroupRules[].{Egress:IsEgress,Proto:IpProtocol,From:FromPort,To:ToPort,Source:ReferencedGroupInfo.GroupId,Cidr:CidrIpv4}' --output table

  echo "Connection from inside the cluster (an app pod) must work:"
  "$(dirname "$0")/../k3s-exec.sh" "kubectl -n app exec deploy/cloud5-app -- python -c \"import socket,os; socket.create_connection((os.environ['DB_HOST'],5432),timeout=5); print('  pod -> RDS:5432 OK')\""
  echo "RESULT: PASS"
} | tee "$out"
