```sh
# 1. Запустить minikube
minikube start
# 2. Соберать docker-образ (важно: для minikube!)
eval $(minikube docker-env)
docker build -t custom-app:1.0 .
# 3. Запустить деплой всего приложения
./deploy.sh
# 4. Открыть сервис наружу
kubectl port-forward svc/custom-app-service -n logging-system 8080:80
