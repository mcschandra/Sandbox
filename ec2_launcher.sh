#!/bin/bash
#ensure jq is installed
if ! command -v jq &> /dev/null; then
    echo "Error: 'jq' is not installed. Please install it to run this script."
    exit 1
fi

echo "--- Advanced AWS Instance Launcher ---"

# --- 1. INSTANCE NAME ---
read -p "Enter Instance Name: " INSTANCE_NAME

# --- 2. SELECT AMI CATEGORY & IMAGE ---
echo "Select OS Type:"
options=("Amazon Linux 2023" "Ubuntu 24.04 LTS" "Windows Server 2022" "Red Hat 9")
select OS in "${options[@]}"; do
    case $OS in
        "Amazon Linux 2023")
            AMI_ID=$(aws ec2 describe-images --owners amazon --filters "Name=name,Values=al2023-ami-2023*-kernel-6.1-x86_64" --query 'sort_by(Images, &CreationDate)[-1].ImageId' --output text)
            break;;
        "Ubuntu 24.04 LTS")
            AMI_ID=$(aws ec2 describe-images --owners 099720109477 --filters "Name=name,Values=ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*" --query 'sort_by(Images, &CreationDate)[-1].ImageId' --output text)
            break;;
        "Windows Server 2022")
            AMI_ID=$(aws ec2 describe-images --owners amazon --filters "Name=name,Values=Windows_Server-2022-English-Full-Base-*" --query 'sort_by(Images, &CreationDate)[-1].ImageId' --output text)
            break;;
        "Red Hat 9")
            AMI_ID=$(aws ec2 describe-images --owners 309956199498 --filters "Name=name,Values=RHEL-9.*_HVM-*-x86_64-*" --query 'sort_by(Images, &CreationDate)[-1].ImageId' --output text)
            break;;
    esac
done

echo "Using AMI: $AMI_ID ($OS)"

# --- 3. SELECT INSTANCE TYPE ---
echo "Select Instance Type:"
TYPES=("t3.micro" "t3.small" "c7i-flex.large" "m7i-flex.large" "Enter Custom Type")
select CHOICE in "${TYPES[@]}"; do
    if [ "$CHOICE" == "Enter Custom Type" ]; then
        read -p "Type your instance type (e.g., c5.xlarge): " INST_TYPE
        break
    elif [ -z "$CHOICE" ]; then
        echo "Invalid selection."
    else
        INST_TYPE=$CHOICE
        break
    fi
done

# --- 4. SSH KEY CONFIGURATION ---
echo "How would you like to handle SSH keys?"
echo "1) Use existing AWS Key Pair"
echo "2) Inject local public key (~/.ssh/id_rsa.pub) via User Data"
read -p "Choice (1/2): " KEY_CHOICE

USER_DATA_PARAM=""
KEY_NAME_PARAM=""

if [ "$KEY_CHOICE" == "1" ]; then
    echo "Fetching AWS Key Pairs..."
    KEYS=$(aws ec2 describe-key-pairs --query 'KeyPairs[*].KeyName' --output text)
    select K_NAME in $KEYS; do
        KEY_NAME_PARAM="--key-name $K_NAME"
        break
    done
else
    read -p "Enter path to local public key [default: ~/.ssh/id_rsa.pub]: " PUB_KEY_PATH
    PUB_KEY_PATH=${PUB_KEY_PATH:-~/.ssh/id_rsa.pub}
    
    if [ -f "$PUB_KEY_PATH" ]; then
        PUB_KEY_CONTENT=$(cat "$PUB_KEY_PATH")
        # Create a user-data script to append the key to authorized_keys
        cat <<EOF > user_data_script.sh
#!/bin/bash
echo "$PUB_KEY_CONTENT" >> /home/ec2-user/.ssh/authorized_keys
echo "$PUB_KEY_CONTENT" >> /home/ubuntu/.ssh/authorized_keys
EOF
        USER_DATA_PARAM="--user-data file://user_data_script.sh"
        echo "Local key will be injected via User Data."
    else
        echo "File not found! Proceeding without key injection."
    fi
fi

# --- 5. SECURITY GROUPS ---
echo "Fetching Security Groups..."
SGS=$(aws ec2 describe-security-groups --query 'SecurityGroups[*].{ID:GroupId,Name:GroupName}' --output json)
select SG_JSON in $(echo "$SGS" | jq -c '.[]'); do
    SG_ID=$(echo "$SG_JSON" | jq -r '.ID')
    break
done

# --- 6. EXECUTION ---

echo "Launching $INST_TYPE instance..."
   aws ec2 run-instances \
        --image-id "$AMI_ID" \
        --instance-type "$INST_TYPE" \
        --security-group-ids "$SG_ID" \
        $KEY_NAME_PARAM \
        $USER_DATA_PARAM \
        --tag-specifications "ResourceType=instance,Tags=[{Key=Name,Value=$INSTANCE_NAME}]" \
        --query 'Instances[].{
        Name: Tags[?Key==`Name`].Value | [0],
        ID: InstanceId,
        IP: PublicIpAddress,
        AZ: Placement.AvailabilityZone
    }' \
    --output table

# Cleanup temporary file if it exists
[ -f user_data_script.sh ] && rm user_data_script.sh

