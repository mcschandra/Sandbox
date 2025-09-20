#installing aws cli in termux

#update package
pkg update && pkg upgrade -y

#install python & pip
pkg install python python-pip -y

#install aws cli using pip
pip install awscli -y

#validate
aws --version


