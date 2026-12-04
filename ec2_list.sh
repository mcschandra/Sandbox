aws ec2 describe-instances \
    --query 'Reservations[].Instances[].{
        Name: Tags[?Key==`Name`].Value | [0], 
        ID: InstanceId,
        IP: PublicIpAddress, 
        AZ: Placement.AvailabilityZone
    }' \
    --output table

