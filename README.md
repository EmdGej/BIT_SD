```sh
# 1. Запустить minikube
minikube start
# 2. Собрать docker-образ
eval $(minikube docker-env)
docker build -t custom-app:1.0 .
# 3. Запустить деплой всего приложения
./deploy.sh
# 4. Запустить minikube tunnel
minikube tunnel
# 5. Можно выполнять команды из вывода deploy.sh
